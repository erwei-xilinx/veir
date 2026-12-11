module

public import Veir.Air.Race
public import Veir.Air.ChanRange

namespace Veir.Air

@[expose] public section

/-! # D82: tokens are the only order between events, for memory

A channel moves data from a put to its gets. It does not order any third op: a get having
completed does not, by itself, order anything after the put's reads (SEMANTICS.md D82). So two
events that touch a common element, one writing it, must be ordered by a token path, unless they
are the two ends of one transfer, which the channel orders element by element (D36a, checked by
the channel model).

`tokRaceFreeB` decides this on footprints given as ranges, comparing only events that touch a
common buffer, and `tokRaceFree_of_tokRaceFreeB` proves it sound.
-/

/-- Position `q` is in one of `a`'s ranges. -/
def RAcc.Covers (a : RAcc) (q : Int) : Prop := ∃ r ∈ a.ranges, r.1 ≤ q ∧ q < r.2

/-- Two range accesses touch a common position of a common buffer, one of them writing. -/
def RAcc.Conflicts (a b : RAcc) : Prop :=
  a.buf = b.buf ∧ (a.kind = .write ∨ b.kind = .write) ∧ ∃ q, a.Covers q ∧ b.Covers q

def rangesMeetB (r s : Int × Int) : Bool := decide (max r.1 s.1 < min r.2 s.2)

theorem rangesMeetB_iff {r s : Int × Int} :
    rangesMeetB r s = true ↔ ∃ q, (r.1 ≤ q ∧ q < r.2) ∧ (s.1 ≤ q ∧ q < s.2) := by
  simp only [rangesMeetB, decide_eq_true_eq]
  constructor
  · intro h
    refine ⟨max r.1 s.1, ⟨?_, ?_⟩, ⟨?_, ?_⟩⟩ <;> omega
  · rintro ⟨q, ⟨h1, h2⟩, ⟨h3, h4⟩⟩
    omega

def RAcc.conflictsB (a b : RAcc) : Bool :=
  a.buf == b.buf && (a.kind == .write || b.kind == .write) &&
    a.ranges.any fun r => b.ranges.any fun s => rangesMeetB r s

theorem RAcc.conflictsB_iff {a b : RAcc} : a.conflictsB b = true ↔ a.Conflicts b := by
  simp only [RAcc.conflictsB, RAcc.Conflicts, RAcc.Covers, Bool.and_eq_true, Bool.or_eq_true,
    beq_iff_eq, List.any_eq_true, rangesMeetB_iff]
  constructor
  · rintro ⟨⟨hb, hw⟩, r, hr, s, hs, q, hq1, hq2⟩
    exact ⟨hb, hw, q, ⟨r, hr, hq1⟩, ⟨s, hs, hq2⟩⟩
  · rintro ⟨hb, hw, q, ⟨r, hr, hq1⟩, ⟨s, hs, hq2⟩⟩
    exact ⟨⟨hb, hw⟩, r, hr, s, hs, q, hq1, hq2⟩

theorem RAcc.Conflicts.symm {a b : RAcc} (h : a.Conflicts b) : b.Conflicts a := by
  obtain ⟨hb, hw, q, ha, hb'⟩ := h
  exact ⟨hb.symm, hw.symm, q, hb', ha⟩

/-- **D82.** Every pair of distinct events that conflict is ordered by a token path, unless they
are the two ends of a transfer (`ex`). -/
def TokRaceFree (g : DepGraph) (fp : Nat → List RAcc) (ex : Nat → Nat → Bool) : Prop :=
  ∀ u v, u < g.size → v < g.size → u ≠ v → ex u v = false → ex v u = false →
    (∃ a ∈ fp u, ∃ b ∈ fp v, a.Conflicts b) → DepGraph.Reach g u v ∨ DepGraph.Reach g v u

/-! ### Which events touch each buffer -/

def addEv (idx : Array (List Nat)) (u : Nat) (as : List RAcc) : Array (List Nat) :=
  as.foldl (fun idx a => idx.modify a.buf (u :: ·)) idx

/-- For each buffer below `nb`, the events among `0, …, n-1` whose footprint touches it. -/
def bufIdx (n : Nat) (fp : Nat → List RAcc) (nb : Nat) : Array (List Nat) :=
  (List.range n).foldl (fun idx u => addEv idx u (fp u)) (Array.replicate nb [])

/-- The same, counting only the accesses that write. -/
def bufIdxW (n : Nat) (fp : Nat → List RAcc) (nb : Nat) : Array (List Nat) :=
  bufIdx n (fun v => (fp v).filter (·.kind == .write)) nb

theorem size_addEv (idx : Array (List Nat)) (u : Nat) (as : List RAcc) :
    (addEv idx u as).size = idx.size := by
  induction as generalizing idx with
  | nil => rfl
  | cons a as ih => simp [addEv, List.foldl_cons] at ih ⊢; rw [ih]; simp

theorem getD_modify_cons {idx : Array (List Nat)} {i j w u : Nat}
    (h : w ∈ idx.getD j []) : w ∈ (idx.modify i (u :: ·)).getD j [] := by
  simp only [Array.getD_eq_getD_getElem?, Array.getElem?_modify] at h ⊢
  by_cases hij : i = j
  · subst hij
    cases hx : idx[i]? with
    | none => simp [hx] at h
    | some l => simp [hx] at h ⊢; exact Or.inr h
  · simp [hij]; exact h

theorem getD_modify_self {idx : Array (List Nat)} {i u : Nat} (hi : i < idx.size) :
    u ∈ (idx.modify i (u :: ·)).getD i [] := by
  simp [Array.getD_eq_getD_getElem?, hi, Array.getElem_modify]

theorem mem_addEv_keep {idx : Array (List Nat)} {u w j : Nat} {as : List RAcc}
    (h : w ∈ idx.getD j []) : w ∈ (addEv idx u as).getD j [] := by
  induction as generalizing idx with
  | nil => exact h
  | cons a as ih =>
    simp only [addEv, List.foldl_cons] at ih ⊢
    exact ih (getD_modify_cons h)

theorem mem_addEv_new {idx : Array (List Nat)} {u : Nat} {as : List RAcc} {a : RAcc}
    (ha : a ∈ as) (hb : a.buf < idx.size) : u ∈ (addEv idx u as).getD a.buf [] := by
  induction as generalizing idx with
  | nil => cases ha
  | cons a' as ih =>
    simp only [addEv, List.foldl_cons] at ih ⊢
    rcases List.mem_cons.mp ha with rfl | ha
    · exact mem_addEv_keep (getD_modify_self hb)
    · exact ih ha (by simpa using hb)

theorem bufIdx_spec (fp : Nat → List RAcc) (nb : Nat) (k : Nat) :
    ((List.range k).foldl (fun idx u => addEv idx u (fp u)) (Array.replicate nb [])).size = nb ∧
    ∀ u < k, ∀ a ∈ fp u, a.buf < nb →
      u ∈ ((List.range k).foldl (fun idx u => addEv idx u (fp u)) (Array.replicate nb [])).getD a.buf [] := by
  induction k with
  | zero => simp
  | succ k ih =>
    simp only [List.range_succ, List.foldl_append, List.foldl_cons, List.foldl_nil]
    generalize (List.range k).foldl (fun idx u => addEv idx u (fp u)) (Array.replicate nb []) = T at ih ⊢
    obtain ⟨hs, hm⟩ := ih
    refine ⟨by rw [size_addEv, hs], fun u hu a ha hb => ?_⟩
    by_cases huk : u < k
    · exact mem_addEv_keep (hm u huk a ha hb)
    · obtain rfl : u = k := by omega
      exact mem_addEv_new ha (by rw [hs]; exact hb)

theorem mem_bufIdx {n : Nat} {fp : Nat → List RAcc} {nb u : Nat} {a : RAcc} (hu : u < n)
    (ha : a ∈ fp u) (hb : a.buf < nb) : u ∈ (bufIdx n fp nb).getD a.buf [] :=
  (bufIdx_spec fp nb n).2 u hu a ha hb

theorem mem_bufIdxW {n : Nat} {fp : Nat → List RAcc} {nb u : Nat} {a : RAcc} (hu : u < n)
    (ha : a ∈ fp u) (hw : a.kind = .write) (hb : a.buf < nb) : u ∈ (bufIdxW n fp nb).getD a.buf [] :=
  mem_bufIdx hu (List.mem_filter.mpr ⟨ha, by simp [hw]⟩) hb

/-! ### The check -/

/-- The pairs `u < v` of conflicting events, not two ends of a transfer, that no token path
orders. -/
def tokRaces (g : DepGraph) (fp : Nat → List RAcc) (ex : Nat → Nat → Bool) (nb : Nat) :
    List (Nat × Nat) :=
  let idx := bufIdx g.size fp nb
  let idxW := bufIdxW g.size fp nb
  let rows := g.reachRows
  (List.range g.size).flatMap fun v => (fp v).flatMap fun b =>
    -- A read conflicts only with writers.
    ((if b.kind == .write then idx else idxW).getD b.buf []).filterMap fun u =>
      if u < v && !ex u v && !ex v u && !g.reachFast rows u v &&
          (fp u).any (fun a => a.conflictsB b) then some (u, v) else none

/-- Every access of every event names a buffer below `nb`. -/
def bufsBelowB (n : Nat) (fp : Nat → List RAcc) (nb : Nat) : Bool :=
  (List.range n).all fun u => (fp u).all fun a => decide (a.buf < nb)

def tokRaceFreeB (g : DepGraph) (fp : Nat → List RAcc) (ex : Nat → Nat → Bool) (nb : Nat) : Bool :=
  bufsBelowB g.size fp nb && (tokRaces g fp ex nb).isEmpty

theorem mem_tokRaces {g : DepGraph} {fp : Nat → List RAcc} {ex : Nat → Nat → Bool} {nb u v : Nat}
    {a b : RAcc} (hv : v < g.size) (hlt : u < v) (ha : a ∈ fp u) (hb : b ∈ fp v)
    (hab : a.Conflicts b) (hnb : a.buf < nb) (hx1 : ex u v = false) (hx2 : ex v u = false)
    (hr : g.reachFast g.reachRows u v = false) : (u, v) ∈ tokRaces g fp ex nb := by
  simp only [tokRaces, List.mem_flatMap, List.mem_range, List.mem_filterMap]
  have hidx : u ∈ ((if b.kind == .write then bufIdx g.size fp nb else bufIdxW g.size fp nb).getD b.buf []) := by
    by_cases hw : b.kind = .write
    · simp only [hw, BEq.rfl, ↓reduceIte]
      rw [← hab.1]; exact mem_bufIdx (Nat.lt_trans hlt hv) ha hnb
    · have hbw : (b.kind == .write) = false := by cases h : b.kind <;> simp_all
      simp only [hbw, Bool.false_eq_true, ↓reduceIte]
      have haw : a.kind = .write := by
        rcases hab.2.1 with h | h
        · exact h
        · exact absurd h hw
      rw [← hab.1]; exact mem_bufIdxW (Nat.lt_trans hlt hv) ha haw hnb
  refine ⟨v, hv, b, hb, u, hidx, ?_⟩
  have hc : (fp u).any (fun a => a.conflictsB b) = true :=
    List.any_eq_true.mpr ⟨a, ha, RAcc.conflictsB_iff.mpr hab⟩
  simp [hlt, hx1, hx2, hc, hr]

/-- **The D82 check is sound**: when it passes, every conflicting pair of events, other than the
two ends of a transfer, is ordered by a token path. -/
theorem tokRaceFree_of_tokRaceFreeB {g : DepGraph} {fp : Nat → List RAcc} {ex : Nat → Nat → Bool}
    {nb : Nat} (h : tokRaceFreeB g fp ex nb = true) : TokRaceFree g fp ex := by
  simp only [tokRaceFreeB, Bool.and_eq_true] at h
  obtain ⟨hbelow, hnil⟩ := h
  have hnil : tokRaces g fp ex nb = [] := List.isEmpty_iff.mp hnil
  have below : ∀ u < g.size, ∀ a ∈ fp u, a.buf < nb := by
    intro u hu a ha
    simp only [bufsBelowB, List.all_eq_true, List.mem_range, decide_eq_true_eq] at hbelow
    exact hbelow u hu a ha
  have reach : ∀ u v a b, v < g.size → u < v → a ∈ fp u → b ∈ fp v → a.Conflicts b →
      ex u v = false → ex v u = false → DepGraph.Reach g u v := by
    intro u v a b hv hlt ha hb hab hx1 hx2
    cases hr : g.reachFast g.reachRows u v with
    | false =>
      have := mem_tokRaces hv hlt ha hb hab (below u (Nat.lt_trans hlt hv) a ha) hx1 hx2 hr
      simp [hnil] at this
    | true =>
      rw [DepGraph.reachFast_eq] at hr
      exact DepGraph.reach_of_reachB hr
  intro u v hu hv hne hx1 hx2 ⟨a, ha, b, hb, hab⟩
  rcases Nat.lt_or_gt_of_ne hne with hlt | hlt
  · exact Or.inl (reach u v a b hv hlt ha hb hab hx1 hx2)
  · exact Or.inr (reach v u b a hu hlt hb ha hab.symm hx2 hx1)

/-! ### Compacting a footprint

An event's footprint may list one access per element it moves. `compactAcc` joins them per buffer
and kind; every position stays covered (`compactAcc_cover`), so the check on the compacted
footprints covers the original ones (`tokRaceFree_of_compact`). -/

def compactAcc (as : List RAcc) : List RAcc :=
  (as.map fun a => (a.buf, a.kind)).eraseDups.map fun (b, k) =>
    ⟨b, k, Chan.joinRanges ((as.filter fun a => a.buf == b && a.kind == k).flatMap (·.ranges))⟩

theorem compactAcc_cover {as : List RAcc} {a : RAcc} (ha : a ∈ as) {q : Int} (hq : a.Covers q) :
    ∃ a' ∈ compactAcc as, a'.buf = a.buf ∧ a'.kind = a.kind ∧ a'.Covers q := by
  obtain ⟨r, hr, h1, h2⟩ := hq
  have hk : (a.buf, a.kind) ∈ (as.map fun a => (a.buf, a.kind)).eraseDups :=
    List.mem_eraseDups.mpr (List.mem_map.mpr ⟨a, ha, rfl⟩)
  refine ⟨_, List.mem_map.mpr ⟨_, hk, rfl⟩, rfl, rfl, ?_⟩
  have hc : Chan.Cov ((as.filter fun x => x.buf == a.buf && x.kind == a.kind).flatMap (·.ranges)) q :=
    ⟨r, List.mem_flatMap.mpr ⟨a, List.mem_filter.mpr ⟨ha, by simp⟩, hr⟩, h1, h2⟩
  exact Chan.joinRanges_cov hc

theorem tokRaceFree_of_compact {g : DepGraph} {fp : Nat → List RAcc} {ex : Nat → Nat → Bool}
    (h : TokRaceFree g (fun v => compactAcc (fp v)) ex) : TokRaceFree g fp ex := by
  intro u v hu hv hne hx1 hx2 ⟨a, ha, b, hb, hab⟩
  obtain ⟨hbuf, hw, q, hqa, hqb⟩ := hab
  obtain ⟨a', ha', hab1, hak, hqa'⟩ := compactAcc_cover ha hqa
  obtain ⟨b', hb', hbb1, hbk, hqb'⟩ := compactAcc_cover hb hqb
  exact h u v hu hv hne hx1 hx2 ⟨a', ha', b', hb', by rw [hab1, hbb1]; exact hbuf,
    by rw [hak, hbk]; exact hw, q, hqa', hqb'⟩


end

end Veir.Air
