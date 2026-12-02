# The binary, built for each platform of the image in the build image tacplus.lock
# pins (multi-arch, Debian 13 like the base below), the one the gates build and
# test it in: the gates build for their runner's machine alone, so a binary of
# theirs cannot ship (tacplus-dev/looper#287). The generated crates are the
# gates' (`tacplus build`). ci/release_test.sh checks this FROM is tacplus.lock's
# build_image; `tacplus pin` moving the lock moves it, in the same commit.
FROM ghcr.io/tacplus-dev/tacplus/build:2.6.1@sha256:91f42995e0e3d6f959a7f75177caf94b2aded90fc36c8492dbcd320ca0d187f5 AS build
WORKDIR /src
COPY Cargo.toml Cargo.lock ./
COPY src src
COPY proto proto
COPY target/generated-sources target/generated-sources
RUN cargo build --release --locked

# Runtime base per #2 (hub, 2026-10-27): distroless, pinned by its multi-arch
# index digest, so the base changes only in a commit that moves the digest.
FROM gcr.io/distroless/cc-debian13@sha256:e8343d4a7da8bb210df0c3ea29de38bbadbba6c773bed0cd8bde506fca3a5c44
COPY --from=build /src/target/release/mailbox /usr/local/bin/mailbox
# distroless's nonroot user (65532): the service needs no root (#14).
USER nonroot
ENTRYPOINT ["mailbox"]

# Set by the release (ci/release-image.sh): the version without its v, and the commit.
ARG VERSION=dev
ARG REVISION=unknown
LABEL org.opencontainers.image.source="https://github.com/tacplus-dev/mailbox" \
      org.opencontainers.image.version="$VERSION" \
      org.opencontainers.image.revision="$REVISION"
