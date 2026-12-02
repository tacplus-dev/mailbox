#!/usr/bin/env bash
# Builds a release's image for one platform (.github/workflows/release.yml), on a runner of that platform (native
# arm64 runners, not QEMU: the Dockerfile compiles the binary).
#
# Usage:  ci/release-image.sh VERSION REVISION CONTEXT ARCH [push]
#
# CONTEXT is ci/release-context.sh's. The image is labelled with VERSION (no v) and REVISION, and built into the
# local daemon first, to check that its binary is an ELF for ARCH. With push, it is pushed to $IMAGE by digest
# only, and the digest is written to CONTEXT.ARCH.digest: the release then points its tags at every platform's
# (docker buildx imagetools create). Without, nothing is pushed: the dry run.
set -euo pipefail

version="$1"
revision="$2"
ctx="$(cd "$3" && pwd)"
arch="$4"
push="${5:-}"
image="${IMAGE:-ghcr.io/tacplus-dev/mailbox}"
case "$arch" in
  amd64) machine="x86-64" ;;
  arm64) machine="ARM aarch64" ;;
  *) echo "release-image.sh: unsupported platform $arch (amd64, arm64)" >&2; exit 1 ;;
esac

build=(docker buildx build --platform "linux/$arch" --build-arg "VERSION=$version" --build-arg "REVISION=$revision")

checked="mailbox-release-check:$arch"
"${build[@]}" --output "type=docker,name=$checked" "$ctx"
cid="$(docker create "$checked")"
trap 'docker rm -f "$cid" >/dev/null' EXIT
docker cp "$cid:/usr/local/bin/mailbox" "$ctx.$arch.bin"
got="$(file -b "$ctx.$arch.bin")"
[[ "$got" == ELF*"$machine"* ]] || { echo "release-image.sh: linux/$arch: /usr/local/bin/mailbox is $got" >&2; exit 1; }
echo "linux/$arch: $got"
labels="$(docker image inspect -f '{{json .Config.Labels}}' "$checked")"
echo "linux/$arch: labels $labels"
[[ "$(jq -r '."org.opencontainers.image.version"' <<< "$labels")" == "$version" \
   && "$(jq -r '."org.opencontainers.image.revision"' <<< "$labels")" == "$revision" ]] \
  || { echo "release-image.sh: linux/$arch: not labelled $version $revision" >&2; exit 1; }

[[ "$push" == push ]] || exit 0
"${build[@]}" --output "type=image,name=$image,push-by-digest=true,name-canonical=true,push=true" \
  --metadata-file "$ctx.$arch.json" "$ctx"
digest="$(jq -r '."containerimage.digest"' "$ctx.$arch.json")"
echo "linux/$arch: $image@$digest"
echo "$image@$digest" > "$ctx.$arch.digest"
