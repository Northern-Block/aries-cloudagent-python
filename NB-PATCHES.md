# NB-PATCHES: fixes carried on nb/1.6.3

**Upstream:** `digital-credential-frameworks/acapy` release `1.6.3` (commit `d6104eabda18e6ccb5a32156c85ec4056db1b154`) · **Line created:** 2026-12-16 · **Image variant:** standard (no BBS), linux/amd64 (AWS-196 decision d: confirmed: no agent uses BBS (Subhasis, 2026-12-15))

One row per fix we carry on this line, added in the same pull request as the fix. Every NB commit on the line (after the upstream commit above) belongs to a row. A fix that upstream has merged into a release is dropped from the next line (status "dropped, upstream has it").

| Our PR | Upstream PR | Status | Upstream release that contains it | Notes |
|---|---|---|---|---|
| (this line's first PR: build workflow, NB-PATCHES.md) | — | NB only (pipeline) | — | `nb-build-push.yml`, `nb-pr-check.yml`, `.github/actions/nb-build`, `.trivyignore.yaml`, `.nb/line.env` |
| (to do) dependency bumps msgpack, setuptools, urllib3 | — | to carry (open) | — | msgpack 1.1.2 → 1.2.3, setuptools 70.3.0 → 78.1.1, urllib3 2.7.0 → 2.8.0 (pinned by upstream 1.6.3's lock file). Clears the five Python entries in `.trivyignore.yaml` that end 2027-02-15 (Subhasis, 16 Dec) |

Status values: **carried** (our fix, also proposed upstream), **open upstream** (upstream PR open, not released), **dropped, upstream has it** (in the upstream release named), **NB only** (not for upstream).

## To carry from the previous line (none (first line: legacy branches))

Checklist from the previous line's NB-PATCHES.md. For each row: carry it by pull request into this line (and add its row above), or mark it dropped with the upstream release that contains it.

First release line: the NB commits of the legacy branches (each against the upstream branch it was based on). Carry each by pull request, or mark it dropped if upstream has it.

**`nb/1.6-lts`** (what staging and Cornerstone production run; against upstream `1.6.lts`):

- [ ] `d0fd5d9` Add default record Id as cred_offer_id
- [ ] `0aafedc` fix: optional field validation on the verifier side in DIFields
- [ ] `32c7d68` Add verifier did option to presentation-request to sent the holder
- [ ] `81a7b80` fix: add jsonld revocation support
- [ ] `d6dd720` feat: add jwe api
- [ ] `a4ababd` fix: remove dead V10CredentialExchange import incompatible with 1.6-lts
- [ ] `8f9369a` fix: resolve self-issuance/self-connection OOB and DID exchange errors
- [ ] `11faf33` docs: explain self-issuance OOB/DID-exchange fix
- [ ] `d062ce1` fix: self-issuance with handshake + attached offer failing with record-not-found
- [ ] `2f11f98` fix: look up oob attach connection in the inbound message's profile
- [ ] `ed92e37` docs: remove self-issuance OOB fix writeup per review feedback
- [ ] `6d5cfc9` feat: full JSONPath support via jsonpath_ng.ext with a safety guard

**`nb/main-sync`** (newer work; against upstream `main`):

- [ ] `af3d73c` Add default record Id as cred_offer_id
- [ ] `e893fb7` fix: optional field validation on the verifier side in DIFields
- [ ] `4686c18` Add verifier did option to presentation-request to sent the holder
- [ ] `1ea1e82` fix: add jsonld revocation support
- [ ] `320ec98` feat: add jwe api
- [ ] `c8efe68` fix: remove dead V10CredentialExchange import incompatible with 1.6-lts
- [ ] `b0e0fc0` fix: json-ld revocation
- [ ] `64bfeab` fix: abandon OOB credential offer declined over handshake connection

**`fix/dif-pe-ed25519-2020-and-vcdm2-presentation-context`** (the branch named for the next build; against upstream `main`):

- (no commits that upstream `main` lacks: its content is already upstream)

## Before the first merge

- [ ] `tests` and `PostgreSQL Integration Tests` pass on this line's first PR (upstream code only).
- [ ] This line's `.github/workflows/` compared with nb-tools `docs/allowed-workflows.txt`; any workflow not on the list reported (the weekly check reports it too).
