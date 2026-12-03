# State: mailbox

Overwritten to stay current (loopers and agents). Last updated: 2026-12-02 by looper (#28).

- **Version / line:** 0.1 (v0.1.0, a source tag, Jody 2026-11-07; v0.1.1 the patch for #14); tacplus floor 2.8 (the first line
  whose Rust server binds `(spec.caller_tid)`, #28), pinned to 2.8.0 and its build image by digest in `tacplus.lock`
  (#13), so the build pipeline builds it (#14)
- **Works:** pull delivery for `messaging.Message`: a third consumer group on `messaging.MessageBus.stream` holds
  each delivery as a `HELD` `MailboxEntry`; `ListHeldMail` and `UpdateHeldMail`. Rows live in Stratum only, written
  through its generated write surface (`InsertIfAbsent`, `ReplaceIfUnchanged`, LOCAL durability) and read through
  `Get` and the query plane; nothing is published on the bus for Stratum (#7). Every record-plane call is routed
  (`target_tenant`, tacplus 2.5.3) by a tid, never read from a namespace (which names the tenant, `/tenants/<name>`):
  on the way out the caller's `tid` claim, bound to `tenant` by `(spec.caller_tid)`, a caller with none or naming
  another tenant's tid refused `PERMISSION_DENIED` (#28). A delivery's
  `trace_id` (field 200) rides on the insert it causes (#10), and an `UpdateHeldMail`'s on every get and replace it
  causes, retries included (#11); a `ListHeldMail`'s is threaded to the store's `list` on every page (#12). Optional Gmail watch/send (`Config.gmail`).
- **Released / deployed:** nowhere yet; the hub deploys with fleet-seatrials#3.
- **Known gaps:** no delivery is held yet: a `messaging.Message` names its tenant only by name, and mailbox holds a
  delivery only by the tid messaging is to stamp on it as `Message.tenant` (tacplus-dev/messaging#30, #28). The generated-client half of the store (`RecordPlaneStore`) is not tested against a real Stratum;
  whether Stratum's write side stamps `spiffe_id`/`store_epoch_ms` is unverified (PROPOSALS.md); per-tenant routing
  is tested against the fake only. `ListHeldMail`'s `trace_id` still stops at the generated record reader, which takes none (#12, blocked on
  tacplus-dev/tacplus#313). The lockfile is relocked on tacplus 2.5.3: rsa and crypto-bigint are gone (#5, #8). The build's security
  floor still fails on generated code only: cargo-deny's unlicensed generated crates (#15, needs-decision) and
  gitleaks in the generated tree (tacplus-dev/looper#108); the hand-written findings are fixed (#14: no committed
  test key, the image runs as `nonroot`).
- **Blocked on:** a green security floor on #15 and tacplus-dev/looper#108; #12 (the reader's `trace_id`) on tacplus-dev/tacplus#313; holding deliveries (#28) on tacplus-dev/messaging#30.
