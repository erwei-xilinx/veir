module

public import Veir.Air.Channels

namespace Veir.Air

@[expose] public section

/-! # D77: the order of ops written without `async`

An AIR op written without `async` (a channel transfer, a DMA, a `memref` or `linalg` op, ...) does
not take its place by program order. Its order with the events around it is derived from what they
touch, as `air-dependency` derives it: event `u` before event `v` in program order, at least one of
them written without `async`, is ordered before `v` when

- they touch a common element and one of them writes it (RAW, WAR, WAW), or
- `u` is written without `async` and `v` reads a result of it (an offset included, D62); a result
  of an async op is still ordered only by a token path (D4, D57), or
- they are transfers of one direction on one subchannel (D33),

unless one is a put and the other a get of a subchannel it feeds: the two ends of a transfer are
never ordered, as a rendezvous needs both running. When the other edges still put one end before the
other, the program deadlocks, and is not valid.

Edges join the events themselves, inside hierarchy bodies too (not the hierarchy ops around them).
A hierarchy op written without `async` makes each event inside it count as written without `async`
for the events outside it.
Events of two instances of one concurrent op (herd tiles, segment, launch and rank instances, the
iterations of a parallel loop) are not in program order: a conflict between them stays a race.

`air.wait_all` keeps D1 and D25, and the decisions of D60 still block. Async ops keep their tokens;
they also get the edges above to and from the ops written without `async`.
-/

/-- Whether two events part at two instances of one concurrent op. -/
def threadsConcurrent : List (Bool × Nat × List Int) → List (Bool × Nat × List Int) → Bool
  | a :: as, b :: bs =>
    if a == b then threadsConcurrent as bs else a.1 == b.1 && a.2.1 == b.2.1
  | _, _ => false

/-- Whether two lists of ranges `[lo, hi)` share a position. -/
def rangesMeet (as bs : List (Int × Int)) : Bool :=
  as.any fun (a0, a1) => bs.any fun (b0, b1) => a0 < b1 && b0 < a1

/-- The positions of `as` outside every range of `bs`. -/
def rangesMinus (as bs : List (Int × Int)) : List (Int × Int) :=
  as.flatMap fun r => bs.foldl (init := [r]) fun acc (b0, b1) =>
    acc.flatMap fun (l, h) =>
      if b1 ≤ l || h ≤ b0 then [(l, h)]
      else (if l < b0 then [(l, b0)] else []) ++ (if b1 < h then [(b1, h)] else [])

/-- What a channel event touches, for D77: the positions its pattern names, or its whole buffer
when they are only known when it runs (an offset an event computes, or an `air.channel.issue`). -/
def IProgram.endpointAccess (ip : IProgram) (v : Nat) (ep : Endpoint) : RAcc :=
  let whole := ep.shiftBy.isSome || !ep.dynShift.isEmpty ||
    ((ip.chans[v]?).bind (·.issueId)).isSome
  let ranges :=
    if whole then [(0, (ip.buffers[ep.buf]!.type.numel : Int))]
    else if ep.isPut then runsOf (ep.stream.filterMap id)
    else runsOf ((ep.dst.filter (!·.2)).map (·.1))
  { buf := ep.buf, kind := if ep.isPut then .read else .write, ranges }

/-- D77: each event's dependencies, with the edges derived for the ops written without `async`. -/
def IProgram.deriveOrder (ctx : IRContext OpCode) (ip : IProgram) : IProgram := Id.run do
  let events := ip.prog.events
  let n := events.size
  if !events.any fun e => e.kind.derived || e.kind == .scopeEndBlocking then return ip
  let (fps, _) := ip.footprintsR ctx
  let eps : Array (Option Endpoint) :=
    (Array.range n).map fun v => match ip.endpoint v with
      | .ok (some ep) => some ep
      | _ => none
  let thread (v : Nat) := ip.ctxs[v]!.thread
  -- The hierarchy ops without `async` around an event, by their start events.
  let syncScopes (v : Nat) : List Nat := (thread v).filterMap fun (loop, s, _) =>
    if !loop && events[s]!.op.getNumResults! ctx == 0 then some s else none
  let derived (v : Nat) := events[v]!.kind.derived
  let ends (u v : Nat) : Bool :=
    match eps[u]!, eps[v]! with
    | some a, some b =>
      a.chan == b.chan && a.isPut != b.isPut &&
        (if a.isPut then a.feeds.contains b.slot else b.feeds.contains a.slot)
    | _, _ => false
  -- One of them written without `async`: itself, or a hierarchy op around one and not the other.
  let orders (u v : Nat) : Bool :=
    (derived u || derived v || syncScopes u != syncScopes v) && !ends u v &&
      !threadsConcurrent (thread u) (thread v)
  -- Earlier accesses by buffer, and earlier transfers by subchannel and direction.
  let mut byBuf : Std.HashMap Nat (Array (Nat × RAcc)) := {}
  let mut bySlot : Std.HashMap (String × Bool × List Int) (Array Nat) := {}
  let mut added : Array (List Nat) := Array.replicate n []
  for v in [0:n] do
    let accs := (fps[v]?.getD []) ++ (match eps[v]! with
      | some ep => [ip.endpointAccess v ep]
      | none => [])
    let mut deps : Std.HashSet Nat := {}
    -- The results of ops without `async` it reads, its offsets' included (D62). A result of an
    -- async op is still ordered only by a token path (D4, D57).
    for u in events[v]!.dataDeps ++ ((ip.offsetReads[v]?.getD []).map (·.1)) do
      if u < v && derived u && !deps.contains u && orders u v then deps := deps.insert u
    -- Newest first. A write by an op without `async`, in program order with every event `v` is,
    -- is ordered after whatever touched its elements earlier, so those elements need not be
    -- looked at further back; except by the other ends of a transfer it is (`ends`).
    for a in accs do
      let mut remaining := a.ranges
      let mut coverers : List Nat := []
      for (u, b) in (byBuf.getD a.buf #[]).reverse do
        if remaining.isEmpty && coverers.isEmpty then break
        if !(a.kind == .write || b.kind == .write) || !rangesMeet a.ranges b.ranges then continue
        if !orders u v then continue
        let open_ := rangesMeet remaining b.ranges
        if open_ || coverers.any (ends u ·) then deps := deps.insert u
        if open_ && b.kind == .write && derived u && (thread u).isPrefixOf (thread v) then
          remaining := rangesMinus remaining b.ranges
          if eps[u]!.isSome then coverers := u :: coverers
    if let some ep := eps[v]! then
      let key := (ep.chan, ep.isPut, ep.slot)
      -- The newest one in program order with every event `v` is, itself ordered after the rest.
      for u in (bySlot.getD key #[]).reverse do
        if orders u v then
          deps := deps.insert u
          if derived u && (thread u).isPrefixOf (thread v) then break
      bySlot := bySlot.insert key ((bySlot.getD key #[]).push v)
    for a in accs do
      byBuf := byBuf.insert a.buf ((byBuf.getD a.buf #[]).push (v, a))
    added := added.set! v (deps.toList.mergeSort (· ≤ ·))
  let events := events.mapIdx fun v e =>
    if added[v]!.isEmpty then e else { e with implicitDeps := e.implicitDeps ++ added[v]! }
  return { ip with prog := { ip.prog with events } }

end

end Veir.Air
