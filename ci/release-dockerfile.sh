#!/usr/bin/env bash
# The Dockerfile a release is built from (.github/workflows/release.yml, ci/release-image.sh).
#
# Usage:  ci/release-dockerfile.sh REF
#
# Run in the checkout, with REF fetched. Prints REF's own Dockerfile when it builds the binary itself (a build
# stage `FROM <image> AS build`). A tag from before that (v0.1.0..v0.1.2 COPY a target/release/mailbox the
# gates never built for the image's platform, tacplus-dev/looper#287) is built from this checkout's Dockerfile
# instead, and only when that one's build stage is the build image REF's own tacplus.lock pins: the binary is
# then built by the toolchain its commit pins, as its gates were. Anything else is refused. Tested by
# ci/release_test.sh.
set -euo pipefail

ref="$1"
build_stage() { awk '$1 == "FROM" && $NF == "build" && $(NF - 1) == "AS" { print $2 }'; }

own="$(git show "$ref:Dockerfile")"
if [[ -n "$(build_stage <<< "$own")" ]]; then
  printf '%s\n' "$own"
  exit 0
fi

want="$(git show "$ref:tacplus.lock" | awk '$1 == "build_image:" { print $2 }')"
got="$(build_stage < Dockerfile)"
[[ -n "$got" ]] || { echo "release-dockerfile.sh: neither $ref's Dockerfile nor this one builds the binary" >&2; exit 1; }
if [[ -z "$want" || "$got" != "$want" ]]; then
  echo "release-dockerfile.sh: $ref pins build image '${want:-none}', this Dockerfile builds in $got" >&2
  exit 1
fi
echo "release-dockerfile.sh: $ref's Dockerfile builds no binary: this one, in its build image $got" >&2
cat Dockerfile
