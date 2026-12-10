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
  as.any fun (a0, a1) => bs.any fun (b0, b1) => max a0 b0 < min a1 b1

/-- The positions of `as` outside every range of `bs`. -/
def rangesMinus (as bs : List (Int × Int)) : List (Int × Int) :=
  as.flatMap fun r => bs.foldl (init := [r]) fun acc (b0, b1) =>
    acc.flatMap fun (l, h) =>
      if b1 ≤ l || h ≤ b0 then [(l, h)]
      else (if l < b0 then [(l, b0)] else []) ++ (if b1 < h then [(b1, h)] else [])

/-- At least one of two accesses writes. -/
def conflictKinds (a b : RAcc) : Bool := a.kind == .write || b.kind == .write

/-- What the derivation reads of a program. -/
structure DeriveInput where
  /-- What each event touches. -/
  accs : Nat → List RAcc
  /-- A transfer's subchannel and direction, as a number whose parity is the direction (D33). -/
  slot : Nat → Option Nat
  /-- The events written without `async` whose results it reads. -/
  vals : Nat → List Nat
  /-- Whether `u` is ordered before `v` when they conflict (`orders` in `deriveInput`). -/
  ord : Nat → Nat → Bool
  /-- Whether a write of `w` is ordered after everything earlier that touched what it writes, and
  in program order with everything `v` is in program order with. -/
  covers : Nat → Nat → Bool
  /-- Whether an event is a transfer. -/
  isEnd : Nat → Bool
  /-- Whether two events are the two ends of a transfer. -/
  ends : Nat → Nat → Bool

/-- The earlier events touching what access `a` touches that it must follow, from `L` (earlier
accesses to its buffer, newest first). A write by a covering event orders everything earlier that
touched its positions, so they are not looked at further back (`rem` is what is left), except by
the other ends of a transfer that covering event is (`cov`). -/
def scanMem (ord covers isEnd : Nat → Bool) (ends : Nat → Nat → Bool) (a : RAcc) :
    List (Nat × RAcc) → List (Int × Int) → List Nat → List Nat
  | [], _, _ => []
  | (u, b) :: rest, rem, cov =>
    if rem.isEmpty && cov.isEmpty then []
    else if conflictKinds a b && rangesMeet a.ranges b.ranges && ord u then
      (if rangesMeet rem b.ranges || cov.any (ends u) then [u] else []) ++
        scanMem ord covers isEnd ends a rest
          (if rangesMeet rem b.ranges && b.kind == .write && covers u then rangesMinus rem b.ranges
           else rem)
          (if rangesMeet rem b.ranges && b.kind == .write && covers u && isEnd u then u :: cov
           else cov)
    else scanMem ord covers isEnd ends a rest rem cov

/-- The earlier transfers of the same subchannel and direction it must follow, from `L`, newest
first: up to the newest covering one, itself ordered after the rest. -/
def scanSlot (ord covers : Nat → Bool) : List Nat → List Nat
  | [] => []
  | u :: rest =>
    if ord u then u :: (if covers u then [] else scanSlot ord covers rest)
    else scanSlot ord covers rest

/-- The earlier accesses by buffer and the earlier transfers by slot, newest first. -/
structure DIndex where
  byBuf : Std.HashMap Nat (List (Nat × RAcc)) := {}
  bySlot : Std.HashMap Nat (List Nat) := {}

def addAccs (v : Nat) : Std.HashMap Nat (List (Nat × RAcc)) → List RAcc →
    Std.HashMap Nat (List (Nat × RAcc))
  | m, [] => m
  | m, a :: as => addAccs v (m.insert a.buf ((v, a) :: m.getD a.buf [])) as

def DIndex.add (inp : DeriveInput) (ix : DIndex) (v : Nat) : DIndex :=
  { byBuf := addAccs v ix.byBuf (inp.accs v)
    bySlot := match inp.slot v with
      | some k => ix.bySlot.insert k (v :: ix.bySlot.getD k [])
      | none => ix.bySlot }

namespace DeriveInput

/-- Event `v`'s edges, from the index of the events before it. -/
def edgesWith (inp : DeriveInput) (ix : DIndex) (v : Nat) : List Nat :=
  (inp.vals v).filter (fun u => decide (u < v) && inp.ord u v) ++
  (inp.accs v).flatMap (fun a => scanMem (inp.ord · v) (inp.covers · v) inp.isEnd inp.ends a
      (ix.byBuf.getD a.buf []) a.ranges []) ++
  (match inp.slot v with
    | some k => scanSlot (inp.ord · v) (inp.covers · v) (ix.bySlot.getD k [])
    | none => [])

/-- The index of the events before `v`. -/
def index (inp : DeriveInput) : Nat → DIndex
  | 0 => {}
  | v + 1 => (inp.index v).add inp v

/-- The edges the derivation gives event `v`. -/
def edges (inp : DeriveInput) (v : Nat) : List Nat := inp.edgesWith (inp.index v) v

/-- The edges of events `0 .. n-1`, the index built once. -/
def allEdges (inp : DeriveInput) (n : Nat) : Array (List Nat) :=
  ((List.range n).foldl (fun (st : DIndex × Array (List Nat)) v =>
    (st.1.add inp v, st.2.push (inp.edgesWith st.1 v))) ({}, #[])).2

/-- The rule itself, every pair: `u` before `v`, ordered when they conflict, and in conflict. -/
def fullEdge (inp : DeriveInput) (u v : Nat) : Bool :=
  decide (u < v) && inp.ord u v &&
    ((inp.vals v).contains u ||
     (inp.accs v).any (fun a => (inp.accs u).any fun b =>
        a.buf == b.buf && conflictKinds a b && rangesMeet a.ranges b.ranges) ||
     ((inp.slot v).isSome && inp.slot u == inp.slot v))

/-- The rule's edges into `v`. -/
def fullEdges (inp : DeriveInput) (v : Nat) : List Nat := (List.range v).filter (inp.fullEdge · v)

/-- What the reduction needs of the program. -/
structure Ok (inp : DeriveInput) : Prop where
  endsEnd : ∀ u w, inp.ends u w = true → inp.isEnd w = true
  cover : ∀ u w v, inp.covers w v = true → inp.ord u v = true → inp.ends u w = false →
    inp.ord u w = true
  slotEnds : ∀ u w k, inp.slot u = some k → inp.slot w = some k → inp.ends u w = false

end DeriveInput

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

/-- Whether two endpoints are the two ends of a transfer: a put and a get of a slot it feeds. -/
def endsOf : Option Endpoint → Option Endpoint → Bool
  | some a, some b =>
    a.chan == b.chan && a.isPut != b.isPut &&
      (if a.isPut then a.feeds.contains b.slot else b.feeds.contains a.slot)
  | _, _ => false

/-- What D77 derives from, for a program. -/
def IProgram.deriveInput (ctx : IRContext OpCode) (ip : IProgram) : DeriveInput :=
  let events := ip.prog.events
  let n := events.size
  let fps := (ip.footprintsR ctx).1
  let eps : Array (Option Endpoint) :=
    (Array.range n).map fun v => match ip.endpoint v with
      | .ok (some ep) => some ep
      | _ => none
  let thread (v : Nat) := (ip.ctxs[v]?.map (·.thread)).getD []
  -- The hierarchy ops without `async` around an event, by their start events.
  let syncScopes (v : Nat) : List Nat := (thread v).filterMap fun (loop, s, _) =>
    if !loop && (events[s]?.map (·.op.getNumResults! ctx == 0)).getD false then some s else none
  let derived (v : Nat) := (events[v]?.map (·.kind.derived)).getD false
  -- Subchannels numbered in order of first use; twice that, plus one for a put.
  let slotNo : Std.HashMap (String × List Int) Nat := eps.foldl (init := {}) fun m e =>
    match e with
    | some ep => if m.contains (ep.chan, ep.slot) then m else m.insert (ep.chan, ep.slot) m.size
    | none => m
  { accs := fun v => (fps[v]?.getD []) ++ (match eps[v]?.join with
      | some ep => [ip.endpointAccess v ep]
      | none => [])
    slot := fun v => eps[v]?.join.bind fun ep =>
      slotNo[(ep.chan, ep.slot)]?.map fun k => 2 * k + if ep.isPut then 1 else 0
    vals := fun v => ((events[v]?.map (·.dataDeps)).getD [] ++
      ((ip.offsetReads[v]?.getD []).map (·.1))).filter derived
    -- One of them written without `async`: itself, or a hierarchy op around one and not the other.
    ord := fun u v => (derived u || derived v || syncScopes u != syncScopes v) &&
      !endsOf eps[u]?.join eps[v]?.join && !threadsConcurrent (thread u) (thread v)
    covers := fun w v => derived w && (thread w).isPrefixOf (thread v)
    isEnd := fun v => eps[v]?.join.isSome
    ends := fun u v => endsOf eps[u]?.join eps[v]?.join }

/-- D77: each event's dependencies, with the edges derived for the ops written without `async`
(`DeriveInput.reach_edges_iff`: the same order as the rule's every edge). -/
def IProgram.deriveOrder (ctx : IRContext OpCode) (ip : IProgram) : IProgram :=
  let added := (ip.deriveInput ctx).allEdges ip.prog.events.size
  let events := ip.prog.events.mapIdx fun v e => { e with implicitDeps := e.implicitDeps ++ added[v]! }
  { ip with prog := { ip.prog with events } }

end

end Veir.Air
