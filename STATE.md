# State: mailbox

Overwritten to stay current (loopers and agents). Last updated: 2026-12-02 by looper (#18).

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
- **Released / deployed:** nowhere yet; the hub deploys with fleet-seatrials#3.
- **Known gaps:** the generated-client half of the store (`RecordPlaneStore`) is not tested against a real Stratum;
  whether Stratum's write side stamps `spiffe_id`/`store_epoch_ms` is unverified (PROPOSALS.md); per-tenant routing
  is tested against the fake only. `ListHeldMail`'s `trace_id` still stops at the generated record reader, which takes none (#12: tacplus 2.7's
  traced reader, blocked on #28, tenant routing on 2.7). The lockfile is relocked on tacplus 2.5.3: rsa and crypto-bigint are gone (#5, #8). The build's security
  floor still fails on generated code only: cargo-deny's unlicensed generated crates (#15, fixed in tacplus 2.7, so
  blocked on #28) and rmcp 3.4.1 in the generated `mailbox-model` (#16); the hand-written findings are fixed (#14: no committed
  test key, the image runs as `nonroot`).
- **Blocked on:** #30 (main's gates red: opa at `latest` needs tacplus 2.8, this repository is on 2.6.1), which holds every land; #28 (tenant routing on tacplus 2.7), which holds both #15 (the security floor's unlicensed generated crates) and #12 (the reader's `trace_id`); #16 (rmcp) for a green security floor.
