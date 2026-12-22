module

public import Veir.Air.ChanGlue

namespace Veir.Air

@[expose] public section

/-! # The chunked footprint and chunk condition, from the blocks (phase 1b)

Phase 1 computes a chunked label's footprint by visiting its members (`Chan.chunkSummary`). Here
it is computed from the block's ends (`IProgram.blockRFp`): a member's position at an end is its
pattern's position at its index, so the block's positions there are its pattern's over the
block's interval of indices (`PosSrc.ranges`). `blockRFp_cov` proves it covers every member's
footprint (`IProgram.labelRFp`).
-/

/-- The reads of the values computed offsets come from (D23). -/
def IProgram.dynReads (ip : IProgram) (dyn : List (HVal × Int)) : List RAcc :=
  dyn.filterMap fun (h, _) => match h with
    | .result e _ => some ⟨ip.resultBuf, .read, [(Int.ofNat e, Int.ofNat e + 1)]⟩
    | _ => none

/-- A whole buffer, as one range. -/
def IProgram.wholeR (ip : IProgram) (b : Nat) : List (Int × Int) := [(0, (ip.buffers[b]!.type.numel : Int))]

/-- What the members `[0, len)` of a block read at its source end. -/
def IProgram.blockSrc (ip : IProgram) (sd : SideInfo) (len : Nat) : List RAcc :=
  match sd.shift with
  | some i => [⟨sd.buf, .read, ip.wholeR sd.buf⟩, ⟨ip.resultBuf, .read, [(Int.ofNat i, Int.ofNat i + 1)]⟩] ++
      ip.dynReads sd.dyn
  | none =>
    if sd.dyn.isEmpty then [⟨sd.buf, .read, sd.pat.ranges sd.j0 (sd.j0 + len)⟩]
    else [⟨sd.buf, .read, ip.wholeR sd.buf⟩] ++ ip.dynReads sd.dyn

/-- What the members `[0, len)` of a block touch at one of its destination ends. -/
def IProgram.blockDst (ip : IProgram) (sd : SideInfo) (len : Nat) : List RAcc :=
  let whole : List RAcc := [⟨sd.buf, .write, ip.wholeR sd.buf⟩, ⟨sd.buf, .read, ip.wholeR sd.buf⟩]
  match sd.shift with
  | some iss => whole ++ [⟨ip.resultBuf, .read, [(Int.ofNat iss, Int.ofNat iss + 1)]⟩] ++ ip.dynReads sd.dyn
  | none =>
    if sd.dyn.isEmpty then [⟨sd.buf, .write, sd.pat.ranges sd.j0 (sd.j0 + len)⟩]
    else whole ++ ip.dynReads sd.dyn

/-- A block's chunked labels' footprints, from its ends (`blockRFp_cov`). -/
def IProgram.blockRFp (ip : IProgram) (ca : ChanAnalysis) (cm : ChanModel)
    (rfps0 : Array (List RAcc)) : Chan.RFp
  | .start v => ip.labelRFp ca cm rfps0 (.start v)
  | .finish v => ip.labelRFp ca cm rfps0 (.finish v)
  | .read c =>
    match cm.bmeta[c]?, cm.blocks[c]? with
    | some m, some b =>
      let lo : Int := cm.starts[c]!
      ⟨ip.slotBuf, .write, [(lo, lo + b.len)]⟩ :: ((m.src.map (ip.blockSrc · b.len)).getD [])
    | _, _ => []
  | .push _ => []
  | .pull c i =>
    match cm.bmeta[c]?, cm.blocks[c]? with
    | some m, some b =>
      let lo : Int := cm.starts[c]!
      ⟨ip.slotBuf, .read, [(lo, lo + b.len)]⟩ :: ((((m.dsts[i]?).join).map (ip.blockDst · b.len)).getD [])
    | _, _ => []
  | .xfer c =>
    match cm.bmeta[c]?, cm.blocks[c]? with
    | some m, some b =>
      let lo : Int := cm.starts[c]!
      ⟨ip.slotBuf, .read, [(lo, lo + b.len)]⟩ ::
        ((List.range m.dsts.length).flatMap fun i => (((m.dsts[i]?).join).map (ip.blockDst · b.len)).getD [])
    | _, _ => []

/-- The model's blocks are as `chanModel` builds them: each with its data, and each block's first
element recorded. Checked when the verdict uses the blocks. -/
def ChanModel.blocksSaneB (cm : ChanModel) : Bool :=
  cm.bmeta.size == cm.blocks.size && cm.starts == Chan.startsArr cm.blocks

theorem ChanModel.blockAt_member {cm : ChanModel} (h : cm.blocksSaneB = true) {c a : Nat}
    (hc : c < cm.blocks.size) (ha : a < Chan.blen cm.blocks c) :
    cm.blockAt (Chan.bstart cm.blocks c + a) = some (cm.bmeta[c]!, a) := by
  simp only [blocksSaneB, Bool.and_eq_true, beq_iff_eq] at h
  obtain ⟨hsz, hst⟩ := h
  simp only [blockAt, hst, Chan.blockOf_member hc ha, Option.bind_some]
  have hc' : c < cm.bmeta.size := by rw [hsz]; exact hc
  simp [hc']

theorem ChanModel.start_member {cm : ChanModel} (h : cm.blocksSaneB = true) {c : Nat}
    (hc : c < cm.blocks.size) : cm.starts[c]! = Chan.bstart cm.blocks c := by
  simp only [blocksSaneB, Bool.and_eq_true, beq_iff_eq] at h
  obtain ⟨-, hst⟩ := h
  obtain ⟨_, hs⟩ := Chan.startsArr_spec (bs := cm.blocks)
  rw [hst, getElem!_def, hs c (by omega)]

theorem covers_of_cov {a b : RAcc} (hb : a.buf = b.buf) (hk : a.kind = .write → b.kind = .write)
    (hr : ∀ q, Chan.Cov a.ranges q → Chan.Cov b.ranges q) : Chan.Covers a.toAccess b.toAccess :=
  ⟨hb, hk, fun e he => Chan.elems_cov.mpr (hr e (Chan.elems_cov.mp he))⟩

theorem covers_self (a : RAcc) : Chan.Covers a.toAccess a.toAccess :=
  covers_of_cov rfl id fun _ h => h

/-- An access in `l` is covered by itself, in `l` too. -/
theorem covered_of_mem {a : RAcc} {l : List RAcc} (h : a ∈ l) :
    ∃ b ∈ l.map RAcc.toAccess, Chan.Covers a.toAccess b :=
  ⟨a.toAccess, List.mem_map_of_mem h, covers_self a⟩

/-- A member's slot access, inside its block's. -/
theorem covers_slot {buf : Nat} {kind : AccessKind} {lo : Int} {len a : Nat} (ha : a < len) :
    Chan.Covers (⟨buf, kind, [(lo + a, lo + a + 1)]⟩ : RAcc).toAccess (⟨buf, kind, [(lo, lo + len)]⟩ : RAcc).toAccess :=
  covers_of_cov rfl id fun q ⟨r, hr, h1, h2⟩ => by
    simp at hr; subst hr; exact ⟨(lo, lo + len), by simp, by simp at h1 ⊢; omega, by simp at h2 ⊢; omega⟩

theorem ChanModel.member_meta {cm : ChanModel} (h : cm.blocksSaneB = true) {c : Nat}
    (hc : c < cm.blocks.size) : cm.bmeta[c]? = some cm.bmeta[c]! := by
  simp only [blocksSaneB, Bool.and_eq_true, beq_iff_eq] at h
  have hc' : c < cm.bmeta.size := by rw [h.1]; exact hc
  simp [hc']

/-- **A member's read is inside its block's.** -/
theorem cov_read (ip : IProgram) (ca : ChanAnalysis) (cm : ChanModel) (r0 : Array (List RAcc))
    (h : cm.blocksSaneB = true) {c a : Nat} (hc : c < cm.blocks.size) (ha : a < Chan.blen cm.blocks c) :
    ∀ acc ∈ ip.labelRFp ca cm r0 (.read (Chan.bstart cm.blocks c + a)),
      ∃ b ∈ (ip.blockRFp ca cm r0 (.read c)).map RAcc.toAccess, Chan.Covers acc.toAccess b := by
  have hb := cm.blockAt_member h hc ha
  have hm := cm.member_meta h hc
  have hbl : cm.blocks[c]? = some cm.blocks[c]! := by simp [hc]
  have hlen : cm.blocks[c]!.len = Chan.blen cm.blocks c := rfl
  have hst := cm.start_member h hc
  generalize cm.bmeta[c]! = m at hb hm
  intro acc hacc
  simp only [IProgram.labelRFp, ChanModel.srcLocAt, ChanModel.srcShiftAt, ChanModel.srcDynAt, hb,
    Option.bind_some] at hacc
  simp only [IProgram.blockRFp, hm, hbl, hst, hlen, List.map_cons, List.mem_cons]
  -- The member's slot write, inside the block's.
  have slot : Chan.Covers
      (⟨ip.slotBuf, .write, [(Int.ofNat (Chan.bstart cm.blocks c + a),
        Int.ofNat (Chan.bstart cm.blocks c + a) + 1)]⟩ : RAcc).toAccess
      (⟨ip.slotBuf, .write, [((Chan.bstart cm.blocks c : Int),
        (Chan.bstart cm.blocks c : Int) + (Chan.blen cm.blocks c : Int))]⟩ : RAcc).toAccess := by
    have := covers_slot (buf := ip.slotBuf) (kind := .write) (lo := (Chan.bstart cm.blocks c : Int)) ha
    simpa using this
  cases hs : m.src with
  | none =>
    simp only [hs, Option.bind_none, List.mem_singleton] at hacc
    subst hacc; exact ⟨_, Or.inl rfl, slot⟩
  | some sd =>
    simp only [hs, Option.bind_some, Option.map_some, Option.getD_some] at hacc ⊢
    -- Anything at the source end is in the block's source part.
    have src (x : RAcc) (hx : x ∈ ip.blockSrc sd (Chan.blen cm.blocks c)) :
        ∃ b, (b = (⟨ip.slotBuf, .write, [((Chan.bstart cm.blocks c : Int),
            (Chan.bstart cm.blocks c : Int) + (Chan.blen cm.blocks c : Int))]⟩ : RAcc).toAccess ∨
          b ∈ List.map RAcc.toAccess (ip.blockSrc sd (Chan.blen cm.blocks c))) ∧
          Chan.Covers x.toAccess b :=
      ⟨x.toAccess, Or.inr (List.mem_map_of_mem hx), covers_self x⟩
    cases hl : sd.locAt a with
    | none =>
      simp only [hl, List.mem_singleton] at hacc
      subst hacc; exact ⟨_, Or.inl rfl, slot⟩
    | some bq =>
      obtain ⟨b, q⟩ := bq
      have hloc := hl
      simp only [SideInfo.locAt, Option.map_eq_some_iff, Prod.mk.injEq] at hloc
      obtain ⟨q', hq, hb', hq'⟩ := hloc
      subst hb' hq'
      cases hsh : sd.shift with
      | some i =>
        simp only [hl, hsh, List.cons_append, List.mem_cons] at hacc
        rcases hacc with rfl | rfl | rfl | hd
        · exact ⟨_, Or.inl rfl, slot⟩
        · exact src _ (by simp [IProgram.blockSrc, hsh, IProgram.wholeR])
        · exact src _ (by simp [IProgram.blockSrc, hsh])
        · refine src _ ?_
          simp only [List.nil_append] at hd
          obtain ⟨⟨hv, n⟩, hmem, heq⟩ := List.mem_filterMap.mp hd
          simp only [IProgram.blockSrc, hsh, IProgram.dynReads, List.mem_append, List.mem_filterMap]
          exact Or.inr ⟨(hv, n), hmem, by revert heq; cases hv <;> simp⟩
      | none =>
        by_cases hd : sd.dyn.isEmpty
        · simp only [hl, hsh, hd, ↓reduceIte, List.mem_cons, List.not_mem_nil,
            or_false] at hacc
          rcases hacc with rfl | rfl
          · exact ⟨_, Or.inl rfl, slot⟩
          · refine ⟨(⟨sd.buf, .read, sd.pat.ranges sd.j0 (sd.j0 + Chan.blen cm.blocks c)⟩ : RAcc).toAccess,
              Or.inr (by simp [IProgram.blockSrc, hsh, hd]), ?_⟩
            refine covers_of_cov rfl id fun x ⟨r, hr, h1, h2⟩ => ?_
            simp at hr; subst hr; simp at h1 h2
            have : x = q' := by omega
            subst this
            exact PosSrc.ranges_cov sd.pat (by omega) (by omega) hq
        · simp only [hl, hsh, hd, Bool.false_eq_true, ↓reduceIte, List.cons_append, List.mem_cons] at hacc
          rcases hacc with rfl | rfl | hdr
          · exact ⟨_, Or.inl rfl, slot⟩
          · exact src _ (by simp [IProgram.blockSrc, hsh, hd, IProgram.wholeR])
          · refine src _ ?_
            simp only [List.nil_append] at hdr
            obtain ⟨⟨hv, n⟩, hmem, heq⟩ := List.mem_filterMap.mp hdr
            simp only [IProgram.blockSrc, hsh, hd, Bool.false_eq_true, ↓reduceIte, IProgram.dynReads,
              List.mem_append, List.mem_filterMap]
            exact Or.inr ⟨(hv, n), hmem, by revert heq; cases hv <;> simp⟩

/-- **A member's access at a destination end is inside its block's.** -/
theorem cov_dst (ip : IProgram) (cm : ChanModel) (h : cm.blocksSaneB = true) {c a : Nat}
    (hc : c < cm.blocks.size) (ha : a < Chan.blen cm.blocks c) (i : Nat) :
    ∀ acc ∈ cm.dstAccessR ip (Chan.bstart cm.blocks c + a) i,
      ∃ b ∈ ((((cm.bmeta[c]!.dsts[i]?).join).map (ip.blockDst · (Chan.blen cm.blocks c))).getD []).map
        RAcc.toAccess, Chan.Covers acc.toAccess b := by
  have hb := cm.blockAt_member h hc ha
  generalize cm.bmeta[c]! = m at hb ⊢
  intro acc hacc
  simp only [ChanModel.dstAccessR, ChanModel.dstAt, ChanModel.dstShiftAt, ChanModel.dstDynAt, hb,
    Option.bind_some] at hacc
  cases hs : (m.dsts[i]?).join with
  | none => simp [hs] at hacc
  | some sd =>
    simp only [hs, Option.bind_some, Option.map_some, Option.getD_some] at hacc ⊢
    have mem (x : RAcc) (hx : x ∈ ip.blockDst sd (Chan.blen cm.blocks c)) :
        ∃ b ∈ (ip.blockDst sd (Chan.blen cm.blocks c)).map RAcc.toAccess, Chan.Covers x.toAccess b :=
      covered_of_mem hx
    cases hl : sd.locAt a with
    | none => simp [hl] at hacc
    | some bq =>
      obtain ⟨b, q⟩ := bq
      have hloc := hl
      simp only [SideInfo.locAt, Option.map_eq_some_iff, Prod.mk.injEq] at hloc
      obtain ⟨q', hq, hb', hq'⟩ := hloc
      subst hb' hq'
      cases hsh : sd.shift with
      | some iss =>
        simp only [hl, hsh, List.mem_append] at hacc
        refine mem _ ?_
        simp only [IProgram.blockDst, hsh, List.mem_append]
        rcases hacc with (hw | hr) | hdr
        · exact Or.inl (Or.inl (by simpa [IProgram.wholeR] using hw))
        · exact Or.inl (Or.inr (by simpa using hr))
        · obtain ⟨⟨hv, n⟩, hmem, heq⟩ := List.mem_filterMap.mp hdr
          simp only [IProgram.dynReads, List.mem_filterMap]
          exact Or.inr ⟨(hv, n), hmem, by revert heq; cases hv <;> simp⟩
      | none =>
        by_cases hd : sd.dyn.isEmpty
        · simp only [hl, hsh, hd, ↓reduceIte, List.mem_singleton] at hacc
          subst hacc
          refine ⟨(⟨sd.buf, .write, sd.pat.ranges sd.j0 (sd.j0 + Chan.blen cm.blocks c)⟩ : RAcc).toAccess,
            by simp [IProgram.blockDst, hsh, hd], ?_⟩
          refine covers_of_cov rfl id fun x ⟨r, hr, h1, h2⟩ => ?_
          simp at hr; subst hr; simp at h1 h2
          have : x = q' := by omega
          subst this
          exact PosSrc.ranges_cov sd.pat (by omega) (by omega) hq
        · simp only [hl, hsh, hd, Bool.false_eq_true, ↓reduceIte, List.mem_append] at hacc
          refine mem _ ?_
          simp only [IProgram.blockDst, hsh, hd, Bool.false_eq_true, ↓reduceIte, List.mem_append]
          rcases hacc with hw | hdr
          · exact Or.inl (by simpa [IProgram.wholeR] using hw)
          · obtain ⟨⟨hv, n⟩, hmem, heq⟩ := List.mem_filterMap.mp hdr
            simp only [IProgram.dynReads, List.mem_filterMap]
            exact Or.inr ⟨(hv, n), hmem, by revert heq; cases hv <;> simp⟩

/-- **The blocks' footprint covers every member's** (`Chan.chunked_soundCov`'s `hcov`). -/
theorem blockRFp_cov (ip : IProgram) (ca : ChanAnalysis) (cm : ChanModel) (r0 : Array (List RAcc))
    (h : cm.blocksSaneB = true) :
    ∀ x, Chan.Kinded (Chan.expand cm.blocks cm.graph) x →
      ∀ a ∈ Chan.toLFp (ip.labelRFp ca cm r0) x,
        ∃ b ∈ Chan.toLFp (ip.blockRFp ca cm r0) (Chan.up (Chan.chunkingOf cm.blocks) x), Chan.Covers a b := by
  intro x hx a ha
  simp only [Chan.toLFp, List.mem_map] at ha
  obtain ⟨acc, hacc, rfl⟩ := ha
  -- An element label: its block and index.
  have member (k : Nat) (hk : k < (Chan.expand cm.blocks cm.graph).elems.size) :
      ∃ c, c < cm.blocks.size ∧ ∃ a, a < Chan.blen cm.blocks c ∧ k = Chan.bstart cm.blocks c + a := by
    rw [Chan.expand_size] at hk; exact Chan.exists_member hk
  have hm (c : Nat) (hc : c < cm.blocks.size) : cm.bmeta[c]? = some cm.bmeta[c]! := cm.member_meta h hc
  have hbl (c : Nat) (hc : c < cm.blocks.size) : cm.blocks[c]? = some cm.blocks[c]! := by simp [hc]
  cases x with
  | start v => exact covered_of_mem (by simpa [IProgram.blockRFp, Chan.up] using hacc)
  | finish v => exact covered_of_mem (by simpa [IProgram.blockRFp, Chan.up] using hacc)
  | read k =>
    obtain ⟨c, hc, i, hi, rfl⟩ := member k hx
    simp only [Chan.up, Chan.chunkingOf_chunk hc hi, Chan.toLFp]
    exact cov_read ip ca cm r0 h hc hi acc hacc
  | push k => simp [IProgram.labelRFp] at hacc
  | pull k j =>
    obtain ⟨c, hc, i, hi, rfl⟩ := member k hx.1
    simp only [Chan.up, Chan.chunkingOf_chunk hc hi, Chan.toLFp]
    simp only [IProgram.labelRFp, List.mem_cons] at hacc
    simp only [IProgram.blockRFp, hm c hc, hbl c hc, cm.start_member h hc, List.map_cons, List.mem_cons]
    rcases hacc with rfl | hd
    · exact ⟨_, Or.inl rfl, by
        have := covers_slot (buf := ip.slotBuf) (kind := .read) (lo := (Chan.bstart cm.blocks c : Int)) hi
        simpa [Chan.blen] using this⟩
    · obtain ⟨b, hb, hcov⟩ := cov_dst ip cm h hc hi j acc hd
      exact ⟨b, Or.inr (by simpa [Chan.blen] using hb), hcov⟩
  | xfer k =>
    obtain ⟨c, hc, i, hi, rfl⟩ := member k hx.1
    simp only [Chan.up, Chan.chunkingOf_chunk hc hi, Chan.toLFp]
    simp only [IProgram.labelRFp, List.mem_cons, List.mem_flatMap, List.mem_range] at hacc
    simp only [IProgram.blockRFp, hm c hc, hbl c hc, cm.start_member h hc, List.map_cons, List.mem_cons]
    rcases hacc with rfl | ⟨j, hj, hd⟩
    · exact ⟨_, Or.inl rfl, by
        have := covers_slot (buf := ip.slotBuf) (kind := .read) (lo := (Chan.bstart cm.blocks c : Int)) hi
        simpa [Chan.blen] using this⟩
    · obtain ⟨b, hb, hcov⟩ := cov_dst ip cm h hc hi j acc hd
      refine ⟨b, Or.inr ?_, hcov⟩
      have hn : cm.nDsts (Chan.bstart cm.blocks c + i) = cm.bmeta[c]!.dsts.length := by
        simp [ChanModel.nDsts, cm.blockAt_member h hc hi]
      rw [hn] at hj
      simp only [List.map_flatMap, List.mem_flatMap, List.mem_range]
      exact ⟨j, hj, by simpa [Chan.blen] using hb⟩

end

end Veir.Air
