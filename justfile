# Builds this service standalone from its own repository (tacplus.yaml: floor
# and depends). The looper and the nightly scanner run `just gates`.

TACPLUS := env_var_or_default("TACPLUS_BIN", "tacplus")

default: generate

generate:
  #!/usr/bin/env bash
  set -euo pipefail
  {{TACPLUS}} build --tag latest

# The release scripts and the Dockerfile's build stage (.github/workflows/release.yml, #2).
release-test:
  ci/release_test.sh

# Every later issue (ports, releases) runs this: the release scripts' tests,
# fresh generation, then the generated-code checks, build and test. Exits
# non-zero if any step fails.
gates: release-test generate
  #!/usr/bin/env bash
  set -euo pipefail
  tracked="$(git ls-files target)"
  test -z "$tracked" || { echo "generated files are tracked:" >&2; echo "$tracked" >&2; exit 1; }
  stale="$(git status --porcelain -- proto/registry.yaml)"
  test -z "$stale" || { echo "tacplus rewrote the registry lock; commit it:" >&2; echo "$stale" >&2; exit 1; }
  cargo build --locked
  cargo test --locked
  echo "gates: ok"
