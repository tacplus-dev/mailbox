#!/usr/bin/env bash
# The build context of a release's image (.github/workflows/release.yml): what the Dockerfile COPYs, from the
# released commit after its gates ran, and the Dockerfile ci/release-dockerfile.sh chooses for it.
#
# Usage:  ci/release-context.sh CHECKOUT REVISION OUT
#
# Run in this repository's checkout (its release-dockerfile.sh and, for an older tag, its Dockerfile), with
# REVISION fetched. CHECKOUT is the released commit with its gates run: its sources and the crates its
# `tacplus build` generated (target/generated-sources, never committed). OUT must not exist.
set -euo pipefail

src="$(cd "$1" && pwd)"
revision="$2"
out="$3"
ci="$(cd "$(dirname "$0")" && pwd)"
[[ ! -e "$out" ]] || { echo "release-context.sh: $out exists" >&2; exit 1; }
[[ "$(git -C "$src" rev-parse HEAD)" == "$(git rev-parse "$revision^{commit}")" ]] \
  || { echo "release-context.sh: $src is not at $revision" >&2; exit 1; }
[[ -d "$src/target/generated-sources" ]] || { echo "release-context.sh: $src has no generated crates: run its gates" >&2; exit 1; }

mkdir -p "$out/target"
"$ci/release-dockerfile.sh" "$revision" > "$out/Dockerfile"
cp -R "$src/Cargo.toml" "$src/Cargo.lock" "$src/src" "$src/proto" "$out/"
cp -R "$src/target/generated-sources" "$out/target/"
