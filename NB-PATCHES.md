# NB-PATCHES: fixes carried on nb/1.6.3

**Upstream:** `digital-credential-frameworks/acapy` release `1.6.3` (commit `d6104eabda18e6ccb5a32156c85ec4056db1b154`) · **Line created:** 2026-12-16 · **Image variant:** standard (no BBS), linux/amd64 (AWS-196 decision d: confirmed: no agent uses BBS (Subhasis, 2026-12-15))

One row per fix we carry on this line, added in the same pull request as the fix. Every NB commit on the line (after the upstream commit above) belongs to a row. A fix that upstream has merged into a release is dropped from the next line (status "dropped, upstream has it").

| Our PR | Upstream PR | Status | Upstream release that contains it | Notes |
|---|---|---|---|---|
| (this line's first PR: build workflow, NB-PATCHES.md) | — | NB only (pipeline) | — | `nb-build-push.yml`, `nb-pr-check.yml`, `.github/actions/nb-build`, `.trivyignore.yaml`, `.nb/line.env` |
| (to do) dependency bumps msgpack, setuptools, urllib3 | — | to carry (open) | — | msgpack 1.1.2 → 1.2.3, setuptools 70.3.0 → 78.1.1, urllib3 2.7.0 → 2.8.0 (pinned by upstream 1.6.3's lock file). Clears the five Python entries in `.trivyignore.yaml` that end 2027-02-15 (Subhasis, 16 Dec) |
| `fix/carry-unlanded-nb-fixes-to-1.6.3` | — | carried | — | Default record ID as `cred_offer_id` (from `nb/main-sync` `af3d73c`) |
| `fix/carry-unlanded-nb-fixes-to-1.6.3` | — | carried | — | Optional field validation on the verifier side (DIFields) (from `nb/main-sync` `e893fb7`); includes a fix to the pre-existing `test_constraints` round-trip test, which needed the now-always-serialized `optional` field added to its expected fixture |
| `fix/carry-unlanded-nb-fixes-to-1.6.3` | — | carried | — | Verifier DID option in presentation request (from `nb/main-sync` `4686c18`) |
| `fix/carry-unlanded-nb-fixes-to-1.6.3` | — | carried | — | JSON-LD revocation support, plus follow-up (from `nb/main-sync` `1ea1e82`, `b0e0fc0`); includes a fix to `revoke()` so a `cred_ex_id` that isn't a `V20CredExRecord` (e.g. an Indy-only identifier) no longer 400s before reaching the existing, already-tested `RevocationManager` error handling |
| `fix/carry-unlanded-nb-fixes-to-1.6.3` | — | carried | — | JWE API (from `nb/main-sync` `320ec98`) |
| `fix/carry-unlanded-nb-fixes-to-1.6.3` | — | carried | — | Remove dead `V10CredentialExchange` import (from `nb/main-sync` `c8efe68`) |
| `fix/carry-unlanded-nb-fixes-to-1.6.3` | — | carried | — | Verify OOB connection reuse liveness even when an attachment is present (from `fix/oob-connection-reuse-attachment` `8d4347069`; not previously tracked on this checklist — found during an audit of all NB branches against upstream) |
| `fix/carry-unlanded-nb-fixes-to-1.6.3` | — | NB only (lint/test) | — | ruff lint fixes and the two test corrections above; no behavior change beyond the `revoke()` fix noted above |

Status values: **carried** (our fix, also proposed upstream), **open upstream** (upstream PR open, not released), **dropped, upstream has it** (in the upstream release named), **NB only** (not for upstream).

**Note (2026-12-16):** the 8 items below marked "dropped, upstream has it (1.8.0)" are confirmed merged into `upstream/main` and present in upstream's `1.8.0` release — but **not** in the `1.6.3` tag this line is built from. Choosing to stay on 1.6.3 (LTS) means this line's code does not actually have that functionality today; this is a real, current gap on `nb/1.6.3` relative to `1.8.0`, not just bookkeeping. Flagging for the team's awareness — carrying any of these onto `nb/1.6.3` instead of dropping is a product call, not a technical blocker (all applied and tested cleanly when checked).

## To carry from the previous line (none (first line: legacy branches))

Checklist from the previous line's NB-PATCHES.md. For each row: carry it by pull request into this line (and add its row above), or mark it dropped with the upstream release that contains it.

First release line: the NB commits of the legacy branches (each against the upstream branch it was based on). Carry each by pull request, or mark it dropped if upstream has it.

**`nb/1.6-lts`** (what staging and Cornerstone production run; against upstream `1.6.lts`):

- [x] `d0fd5d9` Add default record Id as cred_offer_id — carried (see table above)
- [x] `0aafedc` fix: optional field validation on the verifier side in DIFields — carried (see table above)
- [x] `32c7d68` Add verifier did option to presentation-request to sent the holder — carried (see table above)
- [x] `81a7b80` fix: add jsonld revocation support — carried (see table above)
- [x] `d6dd720` feat: add jwe api — carried (see table above)
- [x] `a4ababd` fix: remove dead V10CredentialExchange import incompatible with 1.6-lts — carried (see table above)
- [x] `8f9369a` fix: resolve self-issuance/self-connection OOB and DID exchange errors — dropped, upstream has it (1.8.0; see note above — not in 1.6.3)
- [x] `11faf33` docs: explain self-issuance OOB/DID-exchange fix — dropped, upstream has it (1.8.0)
- [x] `d062ce1` fix: self-issuance with handshake + attached offer failing with record-not-found — dropped, upstream has it (1.8.0; see note above — not in 1.6.3)
- [x] `2f11f98` fix: look up oob attach connection in the inbound message's profile — dropped, upstream has it (1.8.0; see note above — not in 1.6.3)
- [x] `ed92e37` docs: remove self-issuance OOB fix writeup per review feedback — dropped, upstream has it (1.8.0)
- [x] `6d5cfc9` feat: full JSONPath support via jsonpath_ng.ext with a safety guard — dropped, upstream has it (1.8.0; see note above — not in 1.6.3)

**`nb/main-sync`** (newer work; against upstream `main`):

- [x] `af3d73c` Add default record Id as cred_offer_id — carried (see table above)
- [x] `e893fb7` fix: optional field validation on the verifier side in DIFields — carried (see table above)
- [x] `4686c18` Add verifier did option to presentation-request to sent the holder — carried (see table above)
- [x] `1ea1e82` fix: add jsonld revocation support — carried (see table above)
- [x] `320ec98` feat: add jwe api — carried (see table above)
- [x] `c8efe68` fix: remove dead V10CredentialExchange import incompatible with 1.6-lts — carried (see table above)
- [x] `b0e0fc0` fix: json-ld revocation — carried (see table above)
- [x] `64bfeab` fix: abandon OOB credential offer declined over handshake connection — dropped, upstream has it (1.8.0; see note above — not in 1.6.3)

**`fix/dif-pe-ed25519-2020-and-vcdm2-presentation-context`** (the branch named for the next build; against upstream `main`):

- (no commits that upstream `main` lacks: its content is already upstream, as of upstream's current `main`, not the 1.6.3 tag — see note above)

**`fix/oob-connection-reuse-attachment`** (found during the NB-branch audit, not previously tracked here):

- [x] `8d4347069` fix: verify OOB connection reuse liveness even when an attachment is present — carried (see table above)

## Before the first merge

- [ ] `tests` and `PostgreSQL Integration Tests` pass on this line's first PR (upstream code only).
- [ ] This line's `.github/workflows/` compared with nb-tools `docs/allowed-workflows.txt`; any workflow not on the list reported (the weekly check reports it too).
