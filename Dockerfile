# Runtime base per #2 (hub, 2026-10-27): distroless. Pinned by digest, never a
# floating tag (#25; tests/dockerfile.rs): the tag's digest of 2026-12-02, moved
# by nightly maintenance (tacplus-dev/looper#234).
FROM gcr.io/distroless/cc-debian13:latest@sha256:e8343d4a7da8bb210df0c3ea29de38bbadbba6c773bed0cd8bde506fca3a5c44
COPY target/release/mailbox /usr/local/bin/mailbox
# distroless's nonroot user (65532): the service needs no root (#14).
USER nonroot
ENTRYPOINT ["mailbox"]
