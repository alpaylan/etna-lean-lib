/-!
# Shared notation of the ETNA properties

ETNA properties are partial: a property whose precondition fails is *discarded*, not passed.
As in the Rocq workloads (QuickChick's `-=>`), a property returns `Option Bool`: `none` is a
discard, `some true` a pass, `some false` a failure.
-/

namespace Etna

/-- `p -=> q`: discard (`none`) unless the precondition `p` holds, then `q`. -/
def implies (p : Bool) (q : Bool) : Option Bool := if p then some q else none

/-- Decidable equality as a `Bool` (QuickChick's `==?`). -/
def eqb {α : Type} [DecidableEq α] (a b : α) : Bool := decide (a = b)

scoped infixr:25 " -=> " => implies
scoped infix:50 " ==? " => eqb

/-- A property "holds" at an input when it is not a failure (a discard holds vacuously). -/
def Holds (r : Option Bool) : Prop := r ≠ some false

end Etna
