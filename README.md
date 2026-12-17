# etna-lean-lib

Shared Lean 4 support library for the [Etna](https://github.com/alpaylan/etna-cli) workloads in
Lean: [etna-lean-bst](https://github.com/alpaylan/etna-lean-bst),
[etna-lean-rbt](https://github.com/alpaylan/etna-lean-rbt) and
[etna-lean-stlc](https://github.com/alpaylan/etna-lean-stlc).

- `EtnaLean/Prop.lean`: the property notation. A property returns `Option Bool`: `none` is a
  discard, `some true` a pass, `some false` a failure (QuickChick's `-=>` and `==?`).
- `EtnaLean/Test.lean`: property tests over [Plausible](https://github.com/leanprover-community/plausible)
  generators (`forAll`, `check`), strategies, the `Workload` record, and the seeded run loop.
  A run is reproducible from its seed, size and attempt budget.
- `EtnaLean/Runner.lean`: the command line. A workload's `Main.lean` is
  `def main := Etna.runMain [W.workload]`, which gives

  ```
  lake exe etna <workload> <variant> <property|all> <strategy> [--seed N] [--size N] [--attempts N]
  lake exe etna list
  ```

  with one JSON line per run: `workload`, `variant`, `property`, `strategy`, `seed`, `size`,
  `attempts`, `tests`, `discards`, `gen_errors`, `foundbug`, `time_s`, `counterexample`.

Lean `v4.36.0`, Plausible `v4.36.0`. Use it from a workload's `lakefile.lean`:

```lean
require «etna-lean-lib» from git "https://github.com/alpaylan/etna-lean-lib" @ "main"
```

Part of [Ephyra](https://github.com/datadog-labs/ephyra)'s bug quantification work.
