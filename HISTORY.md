# History: mailbox

Append-only: add entries at the end, never edit or remove one (CI enforces it). One line each:
`- <YYYY-MM-DD> <who: looper|agent|jody> <kind: issue|decision|release|deploy> <one line> (<links>)`

- 2026-10-29 looper issue Write records to Stratum through its write surface: Stratum no longer ingests them from the event bus (#7, 4c04eee)
- 2026-10-30 looper issue Gates fail on main with tacplus 2.5.3: stale Cargo.lock, and record reader list() now needs target_tenant (#8, 6223871)
- 2026-11-02 looper issue Gates fail on main: Cargo.lock is stale against the chassis tacplus 2.5.6 generates (ed25519-dalek 3, sha2 0.11) (#9, 1f568da)
- 2026-11-03 looper issue Trace propagation: on_message drops the delivery's trace_id on InsertIfAbsentMailboxEntry, and no test asserts it (#10)
- 2026-11-03 looper issue Trace propagation: UpdateHeldMail drops its trace_id on GetMailboxEntry and ReplaceIfUnchangedMailboxEntry, and no test asserts it (#11)
- 2026-11-06 looper issue tacplus floor 2.5 is behind the latest released line (2.6): move the floor to 2.6 and commit tacplus.lock (#13, c9a7b1a)
- 2026-11-08 looper issue Pin the build: floor 2.6 and a committed tacplus.lock, so the build pipeline and its security checks run on this repository (#14, b0067fc)
- 2026-11-30 looper issue Security: curve25519-dalek 5.0.0 (RUSTSEC-2026-0620, AVX-512 backend scalar multiplication bug) via generated crates' ed25519-dalek; relock to 5.1.0 (#26)
- 2026-12-01 looper release v0.1.2 (https://github.com/tacplus-dev/mailbox/releases/tag/v0.1.2)
- 2026-12-09 project looper Pin tacplus main 591a2681 (floor 2.8) and read Secrets from SECRETS_PATH, the pod env only when the file is absent: the operator's secrets file (operator#17); serde_json 1.0.157, quinn-udp 0.5.16, rmcp 3.9.0 for their RUSTSEC advisories
- 2026-12-11 project looper: tacplus pin → main d235a070 (#1261 no network write on fleet config roots, #1260 flock purge) and build image 20261211-b087e16 (go1.27.5, x/net 0.64.0; tacplus#1169)
