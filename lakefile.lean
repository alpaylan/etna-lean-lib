import Lake
open Lake DSL

package «etna-lean-lib» where

require plausible from git "https://github.com/leanprover-community/plausible" @ "v4.36.0"

-- Only these modules belong to the lib: workload packages add their own `EtnaLean.<W>.*` modules.
@[default_target] lean_lib EtnaLean where
  roots := #[`EtnaLean.Prop, `EtnaLean.Test, `EtnaLean.Runner]
