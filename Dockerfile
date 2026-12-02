# Runtime base per #2 (hub, 2026-10-27): distroless.
# Pinned by digest (#20, hub 2026-11-17): the image main names is the image that
# gets built. The digest is cc-debian13's `latest` index on 2026-12-02 (debian
# 13.7). When distroless publishes fixes, move it in a commit of its own (the
# `docker-content-digest` of `curl -sI -H 'Accept: application/vnd.oci.image.index.v1+json'
# https://gcr.io/v2/distroless/cc-debian13/manifests/latest`), and move the
# image's entries in security-baseline.json with it: they name this reference.
FROM gcr.io/distroless/cc-debian13@sha256:e8343d4a7da8bb210df0c3ea29de38bbadbba6c773bed0cd8bde506fca3a5c44
COPY target/release/mailbox /usr/local/bin/mailbox
# distroless's nonroot user (65532): the service needs no root (#14).
USER nonroot
ENTRYPOINT ["mailbox"]
