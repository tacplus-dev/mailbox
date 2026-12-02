#!/usr/bin/env bash
# Tests of the release scripts (.github/workflows/release.yml), each in a scratch repository with the tags given:
# the image tags a release gets (release-tags.sh), whether its GitHub release is Latest (release-latest.sh), its
# notes (release-notes.sh), the Dockerfile it is built from (release-dockerfile.sh) and its build context
# (release-context.sh); and that the Dockerfile builds the binary in the build image tacplus.lock pins and pins
# every base by digest. `just gates` runs it.
#
# Usage:  ci/release_test.sh
set -euo pipefail

ci="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$ci/.." && pwd)"
scratch="$(mktemp -d)"
trap 'rm -rf "$scratch"' EXIT
failures=0

check() { # name got want
  if [[ "$2" == "$3" ]]; then
    echo "ok   $1"
  else
    echo "FAIL $1: got [$2], want [$3]"
    failures=$((failures + 1))
  fi
}

git_() { git -C "$scratch/repo" -c user.name=t -c user.email=t@t "$@"; }

# A fresh repository with one commit per tag given, each tag on its own commit, in that order.
repo() { # tag...
  rm -rf "$scratch/repo"
  git init -q "$scratch/repo"
  local t
  for t in "$@"; do
    git_ commit -q --allow-empty -m "before $t"
    git_ tag "$t"
  done
}
in_repo() { (cd "$scratch/repo" && "$@"); }

# Every script the workflow runs is executable in git.
for s in "$ci"/*.sh; do
  mode="$(git -C "$ci" ls-files -s "$s" 2>/dev/null | cut -c1-6 || true)"
  # Not yet added, or no git here (a checkout another user owns): the file's own mode.
  [[ -n "$mode" ]] || { [[ -x "$s" ]] && mode=100755 || mode=100644; }
  check "$(basename "$s") is executable" "$mode" "100755"
done

# The first release: its own tag and the line's.
repo v0.1.0
check "first release: tags" "$(in_repo "$ci/release-tags.sh" v0.1.0)" "0.1.0 0.1"
check "first release: Latest" "$(in_repo "$ci/release-latest.sh" v0.1.0)" "--latest"
check "first release: notes list every commit" "$(in_repo "$ci/release-notes.sh" v0.1.0 | head -3)" \
  "Changes:

- before v0.1.0 ($(git_ rev-parse --short v0.1.0))"

# A patch moves its line's tag.
repo v0.1.0 v0.1.1
check "patch: moves the line" "$(in_repo "$ci/release-tags.sh" v0.1.1)" "0.1.1 0.1"
check "patch: Latest" "$(in_repo "$ci/release-latest.sh" v0.1.1)" "--latest"
check "patch: notes since the previous release" "$(in_repo "$ci/release-notes.sh" v0.1.1 | head -1)" \
  "Changes since v0.1.0:"
check "patch: only its own commits" "$(in_repo "$ci/release-notes.sh" v0.1.1 | grep -c '^- ')" "1"

# A patch on an older line moves that line only, and is never Latest.
repo v0.1.0 v0.1.1 v0.2.0 v0.1.2
check "older line: its tag only" "$(in_repo "$ci/release-tags.sh" v0.1.2)" "0.1.2 0.1"
check "older line: not Latest" "$(in_repo "$ci/release-latest.sh" v0.1.2)" "--latest=false"
check "older line: notes since that line's last" "$(in_repo "$ci/release-notes.sh" v0.1.2 | head -1)" \
  "Changes since v0.1.1:"
check "newer line: its own line tag" "$(in_repo "$ci/release-tags.sh" v0.2.0)" "0.2.0 0.2"

# A release below its line's highest (published late, as v0.1.0 is after v0.1.2) never moves the line tag back.
repo v0.1.0 v0.1.1 v0.1.2
check "not the line's highest: no line tag" "$(in_repo "$ci/release-tags.sh" v0.1.0)" "0.1.0"
check "not the highest: not Latest" "$(in_repo "$ci/release-latest.sh" v0.1.1)" "--latest=false"
check "the line's highest: the line tag" "$(in_repo "$ci/release-tags.sh" v0.1.2)" "0.1.2 0.1"

# By version, not lexically: 0.1.10 is above 0.1.9, 0.10 above 0.9.
repo v0.1.9 v0.1.10
check "0.1.10 above 0.1.9: line tag" "$(in_repo "$ci/release-tags.sh" v0.1.10)" "0.1.10 0.1"
check "0.1.9 below 0.1.10: no line tag" "$(in_repo "$ci/release-tags.sh" v0.1.9)" "0.1.9"
check "0.1.10 notes since 0.1.9" "$(in_repo "$ci/release-notes.sh" v0.1.10 | head -1)" "Changes since v0.1.9:"
repo v0.9.0 v0.10.0
check "0.10.0 above 0.9.0: Latest" "$(in_repo "$ci/release-latest.sh" v0.10.0)" "--latest"
check "0.9.0 below 0.10.0: not Latest" "$(in_repo "$ci/release-latest.sh" v0.9.0)" "--latest=false"

# A pre-release is not a release: only its own tag, marked pre-release, and never a previous release.
repo v0.1.0 v0.2.0-rc.1 v0.2.0
check "pre-release: its own tag" "$(in_repo "$ci/release-tags.sh" v0.2.0-rc.1)" "0.2.0-rc.1"
check "pre-release: marked" "$(in_repo "$ci/release-latest.sh" v0.2.0-rc.1)" "--prerelease"
check "after a pre-release: notes since the last release" "$(in_repo "$ci/release-notes.sh" v0.2.0 | head -1)" \
  "Changes since v0.1.0:"

# Anything else is refused.
repo v0.1.0
for bad in 0.1.0 v0.1 v0.1.0.1 vX.Y.Z latest; do
  for s in release-tags.sh release-latest.sh release-notes.sh; do
    if in_repo "$ci/$s" "$bad" > /dev/null 2>&1; then
      check "$s refuses $bad" "accepted" "refused"
    else
      check "$s refuses $bad" "refused" "refused"
    fi
  done
done

# The Dockerfile a release builds (release-dockerfile.sh): its own commit's when that builds the binary itself;
# for a tag from before that (v0.1.0..v0.1.2 COPY a prebuilt target/release/mailbox), the current one, only when
# its build stage is the build image the tag's own tacplus.lock pins.
lock_a='ghcr.io/tacplus-dev/tacplus/build:2.6.1@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa'
lock_b='ghcr.io/tacplus-dev/tacplus/build:2.7.0@sha256:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb'
commit_with() { # tag lock-image dockerfile-text
  printf 'tacplus: 2.6.1\nbuild_image: %s\n' "$2" > "$scratch/repo/tacplus.lock"
  printf '%s\n' "$3" > "$scratch/repo/Dockerfile"
  git_ add tacplus.lock Dockerfile
  git_ commit -q -m "$1"
  git_ tag "$1"
}
old="FROM gcr.io/distroless/cc-debian13
COPY target/release/mailbox /usr/local/bin/mailbox"
staged() { printf 'FROM %s AS build\nRUN cargo build --release --locked\nFROM gcr.io/distroless/cc-debian13\n' "$1"; }
repo
commit_with v0.1.0 "$lock_a" "$old"
commit_with v0.2.0 "$lock_a" "$(staged "$lock_a")"
commit_with v0.3.0 "$lock_b" "$(staged "$lock_b")"
check "own Dockerfile when it builds the binary" "$(in_repo "$ci/release-dockerfile.sh" v0.2.0)" "$(staged "$lock_a")"
check "own Dockerfile at its own lock" "$(in_repo "$ci/release-dockerfile.sh" v0.3.0)" "$(staged "$lock_b")"
printf '%s\n' "$(staged "$lock_a")" > "$scratch/repo/Dockerfile"
check "an older tag: the current Dockerfile, on its lock's build image" \
  "$(in_repo "$ci/release-dockerfile.sh" v0.1.0 2>/dev/null)" "$(staged "$lock_a")"
printf '%s\n' "$(staged "$lock_b")" > "$scratch/repo/Dockerfile"
if in_repo "$ci/release-dockerfile.sh" v0.1.0 > /dev/null 2>&1; then
  check "an older tag on another build image: refused" "accepted" "refused"
else
  check "an older tag on another build image: refused" "refused" "refused"
fi
printf '%s\n' "$old" > "$scratch/repo/Dockerfile"
if in_repo "$ci/release-dockerfile.sh" v0.1.0 > /dev/null 2>&1; then
  check "no Dockerfile that builds the binary: refused" "accepted" "refused"
else
  check "no Dockerfile that builds the binary: refused" "refused" "refused"
fi

# The image's build context (release-context.sh): the released commit's sources, the crates its gates
# generated, and the Dockerfile release-dockerfile.sh chooses; never from a checkout at another commit.
mkdir -p "$scratch/repo/src" "$scratch/repo/proto"
echo 'fn main() {}' > "$scratch/repo/src/main.rs"
echo 'syntax = "proto3";' > "$scratch/repo/proto/a.proto"
touch "$scratch/repo/Cargo.toml" "$scratch/repo/Cargo.lock"
printf '%s\n' "$(staged "$lock_a")" > "$scratch/repo/Dockerfile"
git_ add -A
git_ commit -q -m v0.4.0
git_ tag v0.4.0
mkdir -p "$scratch/repo/target/generated-sources/model" "$scratch/repo/target/debug"
touch "$scratch/repo/target/generated-sources/model/lib.rs" "$scratch/repo/target/debug/mailbox"
in_repo "$ci/release-context.sh" "$scratch/repo" v0.4.0 "$scratch/ctx"
check "context: what the Dockerfile COPYs, and no other build output" \
  "$(cd "$scratch/ctx" && find . -type f | sort | tr '\n' ' ')" \
  "./Cargo.lock ./Cargo.toml ./Dockerfile ./proto/a.proto ./src/main.rs ./target/generated-sources/model/lib.rs "
check "context: the commit's own Dockerfile" "$(cat "$scratch/ctx/Dockerfile")" "$(staged "$lock_a")"
if in_repo "$ci/release-context.sh" "$scratch/repo" v0.3.0 "$scratch/ctx2" > /dev/null 2>&1; then
  check "context: a checkout at another commit refused" "accepted" "refused"
else
  check "context: a checkout at another commit refused" "refused" "refused"
fi
rm -rf "$scratch/repo/target/generated-sources"
if in_repo "$ci/release-context.sh" "$scratch/repo" v0.4.0 "$scratch/ctx3" > /dev/null 2>&1; then
  check "context: no generated crates refused" "accepted" "refused"
else
  check "context: no generated crates refused" "refused" "refused"
fi

# This repository's Dockerfile builds the binary for each platform in the build image tacplus.lock pins, the one
# the gates build and test it in, and copies no binary from the build context (tacplus-dev/looper#287).
dockerfile="$root/Dockerfile"
want="$(awk '$1 == "build_image:" { print $2 }' "$root/tacplus.lock")"
check "Dockerfile: the build stage is tacplus.lock's build image" \
  "$(awk '$1 == "FROM" && $NF == "build" && $(NF - 1) == "AS" { print $2 }' "$dockerfile")" "$want"
check "Dockerfile: the binary from the build stage" \
  "$(grep -cxF 'COPY --from=build /src/target/release/mailbox /usr/local/bin/mailbox' "$dockerfile")" "1"
check "Dockerfile: no binary from the build context" "$(grep -cE '^COPY target/release' "$dockerfile")" "0"
check "Dockerfile: the distroless base pinned by digest" \
  "$(grep -cE '^FROM gcr\.io/distroless/cc-debian13@sha256:[0-9a-f]{64}$' "$dockerfile")" "1"
check "Dockerfile: runs as nonroot (#14)" "$(grep -E '^USER ' "$dockerfile" | tail -1)" "USER nonroot"
# Every image the build pulls is pinned by digest, never a moving tag.
while read -r _ image _; do
  if [[ "$image" =~ ^[^@:]+(:[A-Za-z0-9._-]+)?@sha256:[0-9a-f]{64}$ ]]; then
    check "Dockerfile: FROM $image pinned by digest" "pinned" "pinned"
  else
    check "Dockerfile: FROM $image pinned by digest" "unpinned" "pinned"
  fi
done < <(grep -E '^FROM ' "$dockerfile")

if ((failures)); then
  echo "$failures failed"
  exit 1
fi
echo "all passed"
