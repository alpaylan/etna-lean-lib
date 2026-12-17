import Plausible
/-!
# Property tests and the seeded run loop (workload-independent)

A test draws its inputs and evaluates one property: `none` is a discard, `some true` a pass,
`some false` a failure (`EtnaLean/Prop.lean`). The inputs are kept as a thunk of their `repr`s,
forced only for a failure.

`run` threads one `StdGen` from `mkStdGen seed` through every attempt, so a run is reproducible
from its seed, size and attempt budget. Each attempt is one `Gen` call, so a long run needs no
deep monadic recursion.
-/

namespace Etna
open Plausible

/-- One evaluated test: the property's result and the inputs that produced it. -/
structure Outcome where
  result : Option Bool
  inputs : Unit → List String

abbrev Test := Gen Outcome

/-- A named generator for a workload's main input type. -/
structure Strategy (α : Type) where
  name : String
  gen : Gen α

def forAll {α : Type} [Repr α] (g : Gen α) (k : α → Test) : Test := do
  let x ← g
  let o ← k x
  return { o with inputs := fun _ => reprStr x :: o.inputs () }

def check (r : Option Bool) : Test := pure ⟨r, fun _ => []⟩

/-- A workload, as the runner sees it: its variants (`Sf` and the mutants), its strategies, and
the property tests of a variant under a strategy (generated: `tools/gen.py`). -/
structure Workload where
  name : String
  variants : List String
  strategies : List String
  tests : (variant strategy : String) → Option (List (String × Test))

/-- What a run found. `tests` counts the non-discarded attempts, the failing one included. -/
structure Result where
  tests : Nat
  discards : Nat
  failure : Option (List String)
  genErrors : Nat
  nanos : Nat

/-- Run `t` for at most `attempts` attempts (discards included) or until the first failure. -/
def run (t : Test) (seed size attempts : Nat) : IO Result := do
  let t0 ← IO.monoNanosNow
  let mut g : StdGen := mkStdGen seed
  let mut tests := 0
  let mut discards := 0
  let mut genErrors := 0
  for _ in [0:attempts] do
    match ReaderT.run (StateT.run t ⟨g⟩) ⟨size⟩ with
    | Except.error _ => genErrors := genErrors + 1; g := (stdNext g).2
    | Except.ok (o, ⟨g'⟩) =>
      g := g'
      match o.result with
      | none => discards := discards + 1
      | some true => tests := tests + 1
      | some false =>
        let t1 ← IO.monoNanosNow
        return ⟨tests + 1, discards, some (o.inputs ()), genErrors, t1 - t0⟩
  let t1 ← IO.monoNanosNow
  return ⟨tests, discards, none, genErrors, t1 - t0⟩

end Etna
