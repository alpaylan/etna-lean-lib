import Lake
open Lake DSL

package «etna-lean-lib» where

require plausible from git "https://github.com/leanprover-community/plausible" @ "v4.36.0"

@[default_target] lean_lib EtnaLean where
  roots := #[`EtnaLean]
