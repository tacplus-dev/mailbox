# Builds this service standalone from its own repository (tacplus.yaml: floor
# and depends). The looper and the nightly scanner run `just gates`.

TACPLUS := env_var_or_default("TACPLUS_BIN", "tacplus")

default: generate

generate:
  #!/usr/bin/env bash
  set -euo pipefail
  {{TACPLUS}} build --tag latest

# Every later issue (ports, releases) runs this: fresh generation, then the
# generated-code checks, build and test. Exits non-zero if any step fails.
gates: generate
  #!/usr/bin/env bash
  set -euo pipefail
  tracked="$(git ls-files target)"
  test -z "$tracked" || { echo "generated files are tracked:" >&2; echo "$tracked" >&2; exit 1; }
  stale="$(git status --porcelain -- proto/registry.yaml)"
  test -z "$stale" || { echo "tacplus rewrote the registry lock; commit it:" >&2; echo "$stale" >&2; exit 1; }
  cargo metadata --format-version 1 >/dev/null
  echo "==LOCK-BEGIN=="; cat Cargo.lock; echo "==LOCK-END=="
  cargo build
  cargo test
  echo "gates: ok"
