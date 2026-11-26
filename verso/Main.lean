import VersoManual

open Verso Genre Manual InlineLean

set_option warningAsError true

#docs (Manual) composingInvariants "Composing invariants" := :::::::

[Back to the Bloguz article](../posts/composing-invariants/)

Click the tactic `intro s h` to inspect its goal state. After the introduction, `h` gives
both invariants at the current state. The remaining goal is to show that they both hold after
the transition.

```lean
theorem preserveAnd {S : Type} (step : S → S)
    (P Q : S → Prop)
    (hp : ∀ s, P s → P (step s))
    (hq : ∀ s, Q s → Q (step s)) :
    ∀ s, (P s ∧ Q s) → (P (step s) ∧ Q (step s)) := by
  intro s h
  exact ⟨hp s h.1, hq s h.2⟩
```
:::::::

def main (args : List String) : IO UInt32 :=
  manualMain composingInvariants.toPart (options := args) (config := {
    emitHtmlSingle := .immediately
    emitHtmlMulti := .no
  })
