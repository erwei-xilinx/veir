module

public import Veir.Air.ChanGlue

namespace Veir.Air

@[expose] public section

/-! # The effects of labels stay within their footprints

The proven checks assume each label's effect is framed by its footprint (`Chan.LFramed`):
what it writes depends only on what its footprint reads. Here that is proven of the
extraction's own code (`IProgram.fireLabel`), label by label, for the footprints
`IProgram.labelRFp` gives.

- `fireLabel_read`, `readElem_congr`: the read of a stream element (`Chan.Label.read`) writes only
  its slot, and gives the same value, or the same fault, on two states that agree wherever its
  footprint reads.
-/

/-- Two states agree at a location, as the footprints name the state: a slot of an element in
flight (`slotBuf`), an event's results and an issue's offset (`resultBuf`, by event), or memory. -/
def LState.AgreeAt (ip : IProgram) (s s' : LState) (x : Loc) : Prop :=
  if x.1 = ip.slotBuf then s.slots[x.2.toNat]? = s'.slots[x.2.toNat]?
  else if x.1 = ip.resultBuf then
    (∀ i : Nat, s.m.results[(x.2.toNat, i)]? = s'.m.results[(x.2.toNat, i)]?) ∧
      s.shifts[x.2.toNat]? = s'.shifts[x.2.toNat]?
  else s.m.mem[x]? = s'.m.mem[x]?

theorem resolve_congr {m m' : MState} {h : HVal}
    (hr : ∀ e i, h = .result e i → m.results[(e, i)]? = m'.results[(e, i)]?) :
    m.resolve h = m'.resolve h := by
  cases h with
  | tok => rfl
  | val => rfl
  | result e i => simpa [MState.resolve] using hr e i rfl

/-- A run-time offset reads only the event results it names. -/
theorem dynValue_congr {m m' : MState} {dyn : List (HVal × Int)}
    (hr : ∀ p ∈ dyn, ∀ e i, p.1 = .result e i → m.results[(e, i)]? = m'.results[(e, i)]?) :
    dynValue m dyn = dynValue m' dyn := by
  unfold dynValue
  generalize (0 : Int) = a
  induction dyn generalizing a with
  | nil => rfl
  | cons p ps ih =>
    obtain ⟨h, st⟩ := p
    simp only [List.foldlM_cons]
    rw [resolve_congr (fun e i he => hr (h, st) (List.mem_cons_self ..) e i he)]
    cases m'.resolve h >>= Val.toInt? with
    | none => rfl
    | some v =>
      simp only [Option.bind_eq_bind, Option.bind_some]
      exact ih (fun q hq => hr q (List.mem_cons_of_mem _ hq)) _

/-- A read footprint entry covers `x`. -/
theorem lreadsBR_of_mem {rfp : Chan.RFp} {l : Chan.Label} {a : RAcc} {x : Loc}
    (ha : a ∈ rfp l) (hk : a.kind = .read) (hb : a.buf = x.1)
    (hx : Chan.inRanges a.ranges x.2 = true) : Chan.lreadsBR rfp l x = true := by
  simp only [Chan.lreadsBR, List.any_eq_true, Bool.and_eq_true, beq_iff_eq]
  exact ⟨a, ha, ⟨hk, hb⟩, hx⟩

theorem inRanges_one {q : Int} : Chan.inRanges [(q, q + 1)] q = true := by
  simp [Chan.inRanges]; omega

theorem inRanges_whole {p n : Int} (h0 : 0 ≤ p) (h1 : p < n) : Chan.inRanges [(0, n)] p = true := by
  simp [Chan.inRanges]; omega

/-- **The read of a stream element is framed by its footprint.** On two states that agree
wherever `labelRFp` says the read reads, with the same buffers deallocated, `readElem` gives the
same value or the same fault. -/
theorem readElem_congr (ip : IProgram) (ca : ChanAnalysis) (cm : ChanModel)
    (r0 : Array (List RAcc)) (s s' : LState) (k : Nat)
    (hfr : s.m.freed = s'.m.freed)
    (hbuf : ∀ b q, (cm.srcLoc[k]?).join = some (b, q) → b < ip.buffers.size)
    (ha : ∀ x, Chan.lreadsBR (ip.labelRFp ca cm r0) (.read k) x = true → LState.AgreeAt ip s s' x) :
    ip.readElem cm s k = ip.readElem cm s' k := by
  have hslot : ∀ b, b < ip.buffers.size → b ≠ ip.slotBuf := fun b hb h => by
    simp [IProgram.slotBuf] at h; omega
  have hres : ∀ b, b < ip.buffers.size → b ≠ ip.resultBuf := fun b hb h => by
    simp [IProgram.resultBuf] at h; omega
  have hrs : ip.resultBuf ≠ ip.slotBuf := by simp [IProgram.resultBuf, IProgram.slotBuf]
  -- A result the footprint reads agrees.
  have resAgree : ∀ e : Nat, Chan.lreadsBR (ip.labelRFp ca cm r0) (.read k) (ip.resultBuf, (e : Int)) = true →
      (∀ i : Nat, s.m.results[(e, i)]? = s'.m.results[(e, i)]?) ∧ s.shifts[e]? = s'.shifts[e]? := by
    intro e he
    have := ha _ he
    simpa [LState.AgreeAt, hrs] using this
  -- A memory location the footprint reads agrees.
  have memAgree : ∀ b p, b < ip.buffers.size →
      Chan.lreadsBR (ip.labelRFp ca cm r0) (.read k) (b, p) = true → s.m.mem[(b, p)]? = s'.m.mem[(b, p)]? := by
    intro b p hb he
    have := ha _ he
    simpa [LState.AgreeAt, hslot b hb, hres b hb] using this
  unfold IProgram.readElem
  simp only [hfr]
  split
  · rfl
  · cases hloc : (cm.srcLoc[k]?).join with
    | none => rfl
    | some bq =>
      obtain ⟨b', q⟩ := bq
      have hb' := hbuf b' q hloc
      simp only
      obtain ⟨dyn, hdyn⟩ : ∃ d, (cm.srcDyn[k]?).getD [] = d := ⟨_, rfl⟩
      rw [hdyn]
      -- The footprint of this read, as `labelRFp` lists it.
      have hfp : ip.labelRFp ca cm r0 (.read k) =
          (match (cm.srcShift[k]?).join with
            | some i => [⟨ip.slotBuf, .write, [(Int.ofNat k, Int.ofNat k + 1)]⟩,
                ⟨b', .read, [(0, (ip.buffers[b']!.type.numel : Int))]⟩,
                ⟨ip.resultBuf, .read, [(Int.ofNat i, Int.ofNat i + 1)]⟩] ++
                dyn.filterMap fun (h, _) => match h with
                  | .result e _ => some ⟨ip.resultBuf, .read, [(Int.ofNat e, Int.ofNat e + 1)]⟩
                  | _ => none
            | none =>
              if dyn.isEmpty then [⟨ip.slotBuf, .write, [(Int.ofNat k, Int.ofNat k + 1)]⟩, ⟨b', .read, [(q, q + 1)]⟩]
              else [⟨ip.slotBuf, .write, [(Int.ofNat k, Int.ofNat k + 1)]⟩,
                ⟨b', .read, [(0, (ip.buffers[b']!.type.numel : Int))]⟩] ++
                dyn.filterMap fun (h, _) => match h with
                  | .result e _ => some ⟨ip.resultBuf, .read, [(Int.ofNat e, Int.ofNat e + 1)]⟩
                  | _ => none) := by
        simp only [IProgram.labelRFp, hloc, hdyn]
        cases (cm.srcShift[k]?).join <;> rfl
      -- Every result a run-time offset reads is in the footprint, when there is one.
      have dynIn : ∀ p ∈ dyn, ∀ e i, p.1 = .result e i →
          Chan.lreadsBR (ip.labelRFp ca cm r0) (.read k) (ip.resultBuf, (e : Int)) = true := by
        intro p hp e i he
        apply lreadsBR_of_mem (a := ⟨ip.resultBuf, .read, [(Int.ofNat e, Int.ofNat e + 1)]⟩) _ rfl rfl
          (by simp [Chan.inRanges]; omega)
        rw [hfp]
        have hm : (⟨ip.resultBuf, .read, [(Int.ofNat e, Int.ofNat e + 1)]⟩ : RAcc) ∈
            dyn.filterMap (fun (h, _) => match h with
              | .result e _ => some (⟨ip.resultBuf, .read, [(Int.ofNat e, Int.ofNat e + 1)]⟩ : RAcc)
              | _ => none) := by
          rw [List.mem_filterMap]
          exact ⟨p, hp, by obtain ⟨h, st⟩ := p; simp only at he; subst he; rfl⟩
        have hne : dyn.isEmpty = false := by
          cases hd : dyn with
          | nil => simp [hd] at hp
          | cons _ _ => rfl
        cases (cm.srcShift[k]?).join with
        | some i => simp only [List.mem_append]; exact Or.inr hm
        | none => simp only [hne, Bool.false_eq_true, ↓reduceIte, List.mem_append]; exact Or.inr hm
      rw [dynValue_congr (fun p hp e i he => (resAgree e (dynIn p hp e i he)).1 i)]
      cases hdv : dynValue s'.m dyn with
      | none => rfl
      | some d =>
        simp only
        cases hs : (cm.srcShift[k]?).join with
        | some i =>
          have hin : Chan.lreadsBR (ip.labelRFp ca cm r0) (.read k) (ip.resultBuf, (i : Int)) = true := by
            apply lreadsBR_of_mem (a := ⟨ip.resultBuf, .read, [(Int.ofNat i, Int.ofNat i + 1)]⟩) _ rfl rfl
              (by simp [Chan.inRanges]; omega)
            rw [hfp, hs]; simp
          have hgd : s.shifts.getD i 0 = s'.shifts.getD i 0 := by
            simp only [Std.HashMap.getD_eq_getD_getElem?, (resAgree i hin).2]
          simp only [hgd]
          split
          · rfl
          · next hp =>
            simp only [Bool.or_eq_true, decide_eq_true_eq, not_or, Int.not_le, Int.not_lt] at hp
            congr 2
            apply memAgree b' _ hb'
            apply lreadsBR_of_mem (a := ⟨b', .read, [(0, (ip.buffers[b']!.type.numel : Int))]⟩) _ rfl rfl
              (inRanges_whole (by omega) (by omega))
            rw [hfp, hs]; simp
        | none =>
          simp only
          split
          · rfl
          · next hp =>
            simp only [Bool.or_eq_true, decide_eq_true_eq, not_or, Int.not_le, Int.not_lt] at hp
            congr 2
            apply memAgree b' _ hb'
            cases hd : dyn.isEmpty with
            | true =>
              have h0 : dyn = [] := List.isEmpty_iff.mp hd
              subst h0
              have hd0 : d = 0 := by
                have : dynValue s'.m [] = some (0 : Int) := rfl
                rw [this] at hdv; exact (Option.some.inj hdv).symm
              subst hd0
              apply lreadsBR_of_mem (a := ⟨b', .read, [(q, q + 1)]⟩) _ rfl rfl (by simp [Chan.inRanges]; omega)
              rw [hfp, hs]; simp
            | false =>
              apply lreadsBR_of_mem (a := ⟨b', .read, [(0, (ip.buffers[b']!.type.numel : Int))]⟩) _ rfl rfl
                (inRanges_whole (by omega) (by omega))
              rw [hfp, hs]; simp [hd]

/-- **The read of a stream element writes only its slot**: the value `readElem` gives, or a
fault. -/
theorem fireLabel_read (ctx : IRContext OpCode) (ip : IProgram) (ca : ChanAnalysis)
    (cm : ChanModel) (s : LState) (k : Nat) (h : s.m.fault = none) :
    ip.fireLabel ctx ca cm s (.read k) =
      match ip.readElem cm s k with
      | .ok v => { s with slots := s.slots.insert k v }
      | .error e => { s with m := { s.m with fault := some e } } := by
  simp only [IProgram.fireLabel, h, Option.isSome_none, Bool.false_eq_true, ↓reduceIte,
    LState.takeSlots]
  cases ip.readElem cm s k <;> rfl

end

end Veir.Air
