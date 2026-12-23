+++
title = "Matematik öldü, çok yaşa Matematik!"
date = 2026-11-26
description = "A short Lean proof that a transition preserves the conjunction of two invariants."
draft= false
[extra]
math = true
+++

Suppose $f$ is a transition on a state space $S$. If it preserves $P$ and
preserves $Q$, then it also preserves their conjunction.

$$
\forall s \in S,\quad P(s) \land Q(s) \implies P(f(s)) \land Q(f(s)).
$$

In Lean, apply each preservation hypothesis to the corresponding component
of the conjunction.

```lean4
theorem preserveAnd {S : Type} (step : S → S)
    (P Q : S → Prop)
    (hp : ∀ s, P s → P (step s))
    (hq : ∀ s, Q s → Q (step s)) :
    ∀ s, (P s ∧ Q s) → (P (step s) ∧ Q (step s)) := by
  intro s h
  exact ⟨hp s h.1, hq s h.2⟩
```

Click the tactic `intro s h` to inspect its goal state. After the introduction, `h` gives
both invariants at the current state. The remaining goal is to show that they both hold after
the transition.
