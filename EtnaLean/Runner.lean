import EtnaLean.Test
/-!
# The ETNA runner (workload-independent)

A workload repo's `Main.lean` is `def main := Etna.runMain [W.workload]`, giving

    lake exe etna <workload> <variant> <property|all> <strategy> [--seed N] [--size N] [--attempts N]
    lake exe etna list

One JSON line per (variant, property, strategy) run, on stdout:
`{"workload", "variant", "property", "strategy", "seed", "size", "attempts", "tests", "discards",
"gen_errors", "foundbug", "time_s", "counterexample"}`. `counterexample` is the list of inputs'
`repr`s, in the test's argument order, or `null`.
-/
namespace Etna

def jsonStr (s : String) : String := Lean.Json.compress (Lean.Json.str s)

def flag (args : List String) (name : String) (dflt : Nat) : Nat :=
  match args.dropWhile (· != name) with
  | _ :: v :: _ => v.toNat?.getD dflt
  | _ => dflt

/-- The runner's command line, over the given workloads. -/
def runMain (workloads : List Workload) (args : List String) : IO UInt32 := do
  match args with
  | ["list"] =>
    for w in workloads do
      IO.println s!"{w.name}: variants {w.variants}, strategies {w.strategies}"
    return 0
  | w :: v :: p :: s :: rest =>
    let some wl := workloads.find? (·.name == w) | IO.eprintln s!"unknown workload {w}"; return 2
    let some ts := wl.tests v s | IO.eprintln s!"unknown variant {v} or strategy {s}"; return 2
    let sel := if p == "all" then ts else ts.filter (·.1 == p)
    if sel.isEmpty then IO.eprintln s!"unknown property {p}"; return 2
    let seed := flag rest "--seed" 0
    let size := flag rest "--size" 10
    let attempts := flag rest "--attempts" 200000
    for (name, t) in sel do
      let r ← run t seed size attempts
      let cex := match r.failure with
        | none => "null"
        | some xs => "[" ++ ", ".intercalate (xs.map jsonStr) ++ "]"
      let secs := (Float.ofNat r.nanos) / 1e9
      IO.println s!"\{\"workload\": {jsonStr w}, \"variant\": {jsonStr v}, \"property\": {jsonStr name}, \"strategy\": {jsonStr s}, \"seed\": {seed}, \"size\": {size}, \"attempts\": {attempts}, \"tests\": {r.tests}, \"discards\": {r.discards}, \"gen_errors\": {r.genErrors}, \"foundbug\": {r.failure.isSome}, \"time_s\": {secs}, \"counterexample\": {cex}}"
    return 0
  | _ =>
    IO.eprintln "usage: etna <workload> <variant> <property|all> <strategy> [--seed N] [--size N] [--attempts N] | etna list"
    return 2

end Etna
