import Plausible
/-!
# Property tests and the seeded run loop (workload-independent)

A test draws its inputs and evaluates one property: `none` is a discard, `some true` a pass,
`some false` a failure (`EtnaLean/Prop.lean`). The inputs are kept as a thunk of their `repr`s,
forced only for a failure.

Shrinking: every `forAll` level also offers, lazily, the outcomes of the same test with its input
replaced by one of `Shrinkable.shrink` of it (the later inputs are drawn again from the same
generator state, so they stay the same when they do not depend on the earlier ones), and the
candidates of the later levels. `shrink` greedily takes the first candidate that still fails, so
a shrunk counterexample is a failing input by construction.

`run` threads one `StdGen` from `mkStdGen seed` through every attempt, so a run is reproducible
from its seed, size and attempt budget. Each attempt is one `Gen` call, so a long run needs no
deep monadic recursion.
-/

namespace Etna
open Plausible

set_option genSizeOfSpec false in
/-- One evaluated test: the property's result, the inputs that produced it, and (lazily) the
outcomes of the same test on smaller inputs. (No `SizeOf` spec: the candidates sit under
functions in a list, and nothing here needs it.) -/
inductive Outcome where
  | mk (result : Option Bool) (inputs : Unit → List String) (shrinks : Unit → List (Unit → Option Outcome))

namespace Outcome
def result : Outcome → Option Bool | mk r _ _ => r
def inputs : Outcome → Unit → List String | mk _ i _ => i
def shrinks : Outcome → Unit → List (Unit → Option Outcome) | mk _ _ s => s
end Outcome

abbrev Test := Gen Outcome

/-- A named generator for a workload's main input type. -/
structure Strategy (α : Type) where
  name : String
  gen : Gen α

/-- Run the rest of a test, `k y`, from a saved generator state and size. -/
def replay {α : Type} (k : α → Test) (st : ULift StdGen) (size : Nat) (y : α) : Option Outcome :=
  match ReaderT.run (StateT.run (k y) st) ⟨size⟩ with
  | Except.ok (o, _) => some o
  | Except.error _ => none

/-- The outcome `o` of `k x`, as seen from the `forAll` level that drew `x`. -/
partial def level {α : Type} [Repr α] [Shrinkable α] (k : α → Test) (st : ULift StdGen)
    (size : Nat) (x : α) (o : Outcome) : Outcome :=
  .mk o.result (fun _ => reprStr x :: o.inputs ()) fun _ =>
    (Shrinkable.shrink x).map (fun y _ => (replay k st size y).map (level k st size y)) ++
    (o.shrinks ()).map (fun c _ => (c ()).map (level k st size x))

def forAll {α : Type} [Repr α] [Shrinkable α] (g : Gen α) (k : α → Test) : Test := do
  let x ← g
  let st ← get
  let size ← read
  let o ← k x
  return level k st size.down x o

def check (r : Option Bool) : Test := pure (.mk r (fun _ => []) (fun _ => []))

/-- Greedy shrinking: take the first smaller outcome that still fails, at most `steps` times. -/
partial def shrink (o : Outcome) (steps : Nat) : Outcome :=
  if steps = 0 then o else
  let fails (c : Unit → Option Outcome) : Option Outcome :=
    match c () with
    | some o' => if o'.result == some false then some o' else none
    | none => none
  match (o.shrinks ()).findSome? fails with
  | some o' => shrink o' (steps - 1)
  | none => o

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
  failure : Option Outcome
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
        return ⟨tests + 1, discards, some o, genErrors, t1 - t0⟩
  let t1 ← IO.monoNanosNow
  return ⟨tests, discards, none, genErrors, t1 - t0⟩

end Etna
