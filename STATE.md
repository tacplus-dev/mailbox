# State: mailbox

Overwritten to stay current (loopers and agents). Last updated: 2026-12-02 by looper (#2).

- **Version / line:** 0.1 (v0.1.0, a source tag, Jody 2026-11-07; v0.1.1 the patch for #14); tacplus floor 2.6, pinned to
  2.6.1 and its build image by digest in `tacplus.lock` (#13), so the build pipeline builds it (#14)
- **Works:** pull delivery for `messaging.Message`: a third consumer group on `messaging.MessageBus.stream` holds
  each delivery as a `HELD` `MailboxEntry`; `ListHeldMail` and `UpdateHeldMail`. Rows live in Stratum only, written
  through its generated write surface (`InsertIfAbsent`, `ReplaceIfUnchanged`, LOCAL durability) and read through
  `Get` and the query plane; nothing is published on the bus for Stratum (#7). Every record-plane call is routed
  (`target_tenant`, tacplus 2.5.3) to the tid of the row's own namespace, `/tenants/<tid>[/...]`: the delivery's on
  the way in, the caller's verified one on the way out; a delivery in no tenant is dropped (#8). A delivery's
  `trace_id` (field 200) rides on the insert it causes (#10), and an `UpdateHeldMail`'s on every get and replace it
  causes, retries included (#11); a `ListHeldMail`'s is threaded to the store's `list` on every page (#12). Optional Gmail watch/send (`Config.gmail`).
- **Released / deployed:** v0.1.0..v0.1.2 are source tags with no image or GitHub release yet. A tag now runs
  `.github/workflows/release.yml` (#2): the gates on the tag, the image `ghcr.io/tacplus-dev/mailbox:X.Y.Z` (and
  `:X.Y` for the line's highest) built from source for linux/arm64 on a native runner (amd64 off, as the fleets),
  and the GitHub release. The existing tags are published once by hand (`-f publish=true`), after it is on main.
  Not deployed; the hub deploys with fleet-seatrials#3.
- **Known gaps:** the generated-client half of the store (`RecordPlaneStore`) is not tested against a real Stratum;
  whether Stratum's write side stamps `spiffe_id`/`store_epoch_ms` is unverified (PROPOSALS.md); per-tenant routing
  is tested against the fake only. `ListHeldMail`'s `trace_id` still stops at the generated record reader, which takes none (#12, blocked on
  tacplus-dev/tacplus#313). The lockfile is relocked on tacplus 2.5.3: rsa and crypto-bigint are gone (#5, #8). The build's security
  floor still fails on generated code only: cargo-deny's unlicensed generated crates (#15, needs-decision) and
  gitleaks in the generated tree (tacplus-dev/looper#108); the hand-written findings are fixed (#14: no committed
  test key, the image runs as `nonroot`).
- **Blocked on:** a green security floor on #15 and tacplus-dev/looper#108; #12 (the reader's `trace_id`) on tacplus-dev/tacplus#313.
