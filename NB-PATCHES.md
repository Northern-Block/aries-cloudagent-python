# NB-PATCHES: fixes carried on nb/1.8.0

**Upstream:** `digital-credential-frameworks/acapy` release `1.8.0` (commit `0259c9ee93d5fe01400300b6aa5e8a5003b62b5d`) · **Line created:** 2026-12-16 · **Image variant:** standard (no BBS), linux/amd64 (AWS-196 decision d: confirmed: no agent uses BBS (Subhasis, 2026-12-15))

One row per fix we carry on this line, added in the same pull request as the fix. Every NB commit on the line (after the upstream commit above) belongs to a row. A fix that upstream has merged into a release is dropped from the next line (status "dropped, upstream has it").

| Our PR | Upstream PR | Status | Upstream release that contains it | Notes |
|---|---|---|---|---|
| (this line's first PR: build workflow, NB-PATCHES.md) | — | NB only (pipeline) | — | `nb-build-push.yml`, `nb-pr-check.yml`, `.github/actions/nb-build`, `.trivyignore.yaml`, `.nb/line.env` |
| (to do) dependency bumps msgpack, setuptools, urllib3 | — | to carry (open) | — | msgpack 1.1.2 → 1.2.3, setuptools 70.3.0 → 78.1.1, urllib3 2.7.0 → 2.8.0 (pinned by upstream 1.8.0's lock file, same versions as 1.6.3). Clears the five Python entries in `.trivyignore.yaml` that end 2027-02-15 |
| `fix/carry-unlanded-nb-fixes-to-1.8.0` | — | carried | — | Default record ID as `cred_offer_id` |
| `fix/carry-unlanded-nb-fixes-to-1.8.0` | — | carried | — | Optional field validation on the verifier side (DIFields); includes a fix to the pre-existing `test_constraints` round-trip test, which needed the now-always-serialized `optional` field added to its expected fixture |
| `fix/carry-unlanded-nb-fixes-to-1.8.0` | — | carried | — | Verifier DID option in presentation request |
| `fix/carry-unlanded-nb-fixes-to-1.8.0` | — | carried | — | JSON-LD revocation support, plus follow-up; includes a fix to `revoke()` so a `cred_ex_id` that isn't a `V20CredExRecord` (e.g. an Indy-only identifier) no longer 400s before reaching the existing, already-tested `RevocationManager` error handling |
| `fix/carry-unlanded-nb-fixes-to-1.8.0` | — | carried | — | JWE API |
| `fix/carry-unlanded-nb-fixes-to-1.8.0` | — | carried | — | Remove dead `V10CredentialExchange` import |
| `fix/carry-unlanded-nb-fixes-to-1.8.0` | — | carried | — | Verify OOB connection reuse liveness even when an attachment is present (not previously tracked on any NB-PATCHES.md checklist; found during an audit of all NB branches against upstream, 16 Dec) |
| `fix/carry-unlanded-nb-fixes-to-1.8.0` | — | NB only (lint/test) | — | ruff lint fixes and the two test corrections above; no behavior change beyond the `revoke()` fix noted above |
| `fix/connectionless-pres-single-use-nb-1.8.0` | (to open) | carried | — | Present-proof v2.0: `receive_pres` refuses a presentation when the exchange is already `presentation-received` or `done`. In a connectionless (OOB) request the record is found by thread ID alone, so anyone holding the invitation could replace a presentation that was already received and verified. A refused presentation saves nothing and sends no webhook. Upstream `main` (16 Dec) still has the bug |

Status values: **carried** (our fix, also proposed upstream), **open upstream** (upstream PR open, not released), **dropped, upstream has it** (in the upstream release named), **NB only** (not for upstream).

## To carry from the previous line (nb/1.6.3)

Checklist from the previous line's NB-PATCHES.md. For each row: carry it by pull request into this line (and add its row above), or mark it dropped with the upstream release that contains it.

From `nb/1.6.3` (its NB-PATCHES.md):

- [ ] (to do) dependency bumps msgpack, setuptools, urllib3 (upstream —, was: to carry (open))
- [x] Default record ID as `cred_offer_id` — carried (see table above)
- [x] Optional field validation on the verifier side (DIFields) — carried (see table above)
- [x] Verifier DID option in presentation request — carried (see table above)
- [x] JSON-LD revocation support, plus follow-up — carried (see table above)
- [x] JWE API — carried (see table above)
- [x] Remove dead `V10CredentialExchange` import — carried (see table above)
- [x] Verify OOB connection reuse liveness even when an attachment is present — carried (see table above)

**Why this line, not `nb/1.6.3` (16 Dec, Vivek, confirmed by Subhasis):** staging and Cornerstone production run `nb/1.6-lts` today, which has self-issuance/OOB fixes and the JSONPath fix. Those two, plus the "abandon declined OOB offer" fix, are in upstream's `1.8.0` release natively — `nb/1.6.3` doesn't have them (they only landed in upstream after the 1.6.3 tag). Rather than carry all three onto `nb/1.6.3` ourselves, this line starts from `1.8.0`, which already has them, plus whatever else upstream improved between 1.6.3 and 1.8.0. `nb/1.6.3`'s own fix-carrying PR (#17) was closed in favor of this line.

## Before the first merge

- [x] `tests` and `PostgreSQL Integration Tests` pass on this line's first PR (upstream code only).
- [ ] This line's `.github/workflows/` compared with nb-tools `docs/allowed-workflows.txt`; any workflow not on the list reported (the weekly check reports it too).
