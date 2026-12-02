# mailbox

Pull delivery for `messaging.Message`. BIG GOAL 8 Phase 1 item 8.

A third consumer group on `messaging.MessageBus.stream`: every delivery lands
here as its own full copy, and mailbox writes a `HELD` `MailboxEntry` keyed by
the SAME `delivery_id`, holding no message body. `ListHeldMail` answers "do I
have new mail"; `UpdateHeldMail` marks deliveries retrieved, which is what takes
them out of that answer.

It is NOT a second copy of message storage. `messaging.Message` is the permanent
record, with its own c2s query plane, and a client reads the body from there with
an id it already holds.

It WAS the fleet's only consumer of `(spec.ejectionable)` (Phase 0 item 4).
tacplus `cd8829fb` retired that annotation together with the HOT/WARM/COLD
residency model it gated, and this service was migrated off it on 2026-09-20:
`MailboxEntry` now declares
`(spec.record).residency{idle_seconds, deleted_max_age_seconds}` — one clock, per
record TYPE, with no per-row gate — and the sweep's marker half is gone. Nothing
was lost by that: eviction only ever removed a row from MEMORY, leaving it
complete and queryable on disk, so an unpulled delivery needs no pin to survive.

There is no sweep any more, and no kernel state for it to sweep. `MailboxState`
was removed on 2026-09-27 per
`looper/schematic/decisions/kernel-no-durability-user-data-to-stratum-2026-09-25.md`
item 3: a mailbox entry is one person's mail, and kernel holds no user data. Rows
live in stratum only — written through stratum's generated write surface
(`InsertIfAbsentMailboxEntry` to hold a delivery, `ReplaceIfUnchangedMailboxEntry`
to retrieve it, granted by `MailboxEntry`'s `s2s_write` and acked at its declared
`LOCAL` durability), read back through `GetMailboxEntry` and the generated reader
that the file-level `(spec.record_read)` pairs with `MailboxEntry`'s own
`s2s_read` grant, the same pairing `letsencrypt` uses for its certificate.
Rows are no longer published on the record's topic: stratum stopped ingesting
from the event bus (tacplus-dev/stratum#2, mailbox #7). A write's answer is
final, so the `ListHeldMail` a client issues after `UpdateHeldMail` is correct
without a kernel copy behind it; while stratum's redo is unreachable a write is
refused (UNAVAILABLE), `UpdateHeldMail` answers that, and a delivery is not
acknowledged, so it is delivered again.

One consequence, called out because nothing else in the tree says it: the 90-day
`held_since_ms` expiry went with the state root it bounded, and no record-side
clock replaced it. Mailbox entries are now kept for as long as stratum keeps
them.

- Proto: `platform/proto/services/mailbox.proto`
- Language: Rust (matching messaging)
- Build: `just generate` runs `tacplus build` on the floor and `depends` that
  `tacplus.yaml` declares; `just gates` is the check to run before pushing
  (and what the looper and nightly scanner run): the release scripts' tests
  (`ci/release_test.sh`), fresh generation, a check that
  nothing under `target/` is tracked and that `proto/registry.yaml` is
  unchanged, then `cargo build --locked` and `cargo test --locked`. It exits
  non-zero if any step fails
- Design: `platform/decisions/big8-p1-item8-mailbox-service-shape-2026-09-01.md`
  and `workers/big8-p1-mailbox-result.md` (which records the two corrections
  that decision doc invited, and what the sweep actually does)

See `platform/services/vanilla/FAMILY.md` for the ecosystem conventions.

## Releasing

Releases are tags `vMAJOR.MINOR.PATCH` on main (on a `release/MAJOR.MINOR` branch
for a patch to an older line). Fleets pin a release line, `MAJOR.MINOR`
(tacplus-dev/tacplus#180). The line is `0.x` until SeaBeam's launch, when `1.0.0`
is cut. On `0.x` a minor may break; a patch never does. A looper change merged to
main is released as a patch (a fix) or a minor (a feature) by the same run.

To cut one, tag the commit and push the tag:

    git tag -a v0.2.0 -m v0.2.0 <commit> && git push origin v0.2.0

The tag starts `.github/workflows/release.yml`. It runs `ci/release_test.sh`, then
the gates on the tag in the build image its `tacplus.lock` pins
(`ci/release-gates.sh`). It builds the Dockerfile for the workflow's `PLATFORMS`
(`arm64`; `amd64 arm64` builds both into one image), each on a runner of its own
architecture. The Dockerfile compiles the binary in that same build image, from
the tag's sources and the crates its gates generated (`ci/release-context.sh`). The
runtime is `gcr.io/distroless/cc-debian13`, pinned by digest, running as `nonroot`,
labelled with the version and the commit. It pushes
`ghcr.io/tacplus-dev/mailbox:X.Y.Z`, and `:X.Y` when this is the line's highest
release, so the line tag never moves backwards and a patch never moves another
line (`ci/release-tags.sh`). It then creates the GitHub release with the commits
since the previous release (`ci/release-notes.sh`), marked Latest only when it is
the highest (`ci/release-latest.sh`). The package is public: pulls need no
credential. Never move or delete a tag once it is pushed.

Run by hand (Actions, release, Run workflow, or
`gh workflow run release.yml -f tag=vX.Y.Z`), the workflow is a dry run. It builds
the given tag, or HEAD when that tag does not exist yet, and prints the image tags
and notes that release would get. It publishes nothing. With `-f publish=true` it
publishes a tag that already exists, for a tag on a commit without the workflow
(v0.1.0 to v0.1.2, tagged before it). Their Dockerfile copied a prebuilt binary,
so they are built from the current Dockerfile, and only while its build stage is
the build image the tag's own `tacplus.lock` pins (`ci/release-dockerfile.sh`).
Releases run one at a time. Start the next only when the last has finished: a
third queued run cancels the one waiting.
