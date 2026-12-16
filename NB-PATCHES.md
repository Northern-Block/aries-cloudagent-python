# NB-PATCHES: fixes carried on nb/1.8.0

**Upstream:** `digital-credential-frameworks/acapy` release `1.8.0` (commit `0259c9ee93d5fe01400300b6aa5e8a5003b62b5d`) · **Line created:** 2026-12-16 · **Image variant:** standard (no BBS), linux/amd64 (AWS-196 decision d: confirmed: no agent uses BBS (Subhasis, 2026-12-15))

One row per fix we carry on this line, added in the same pull request as the fix. Every NB commit on the line (after the upstream commit above) belongs to a row. A fix that upstream has merged into a release is dropped from the next line (status "dropped, upstream has it").

| Our PR | Upstream PR | Status | Upstream release that contains it | Notes |
|---|---|---|---|---|
| (this line's first PR: build workflow, NB-PATCHES.md) | — | NB only (pipeline) | — | `nb-build-push.yml`, `nb-pr-check.yml`, `.github/actions/nb-build`, `.trivyignore.yaml`, `.nb/line.env` |

Status values: **carried** (our fix, also proposed upstream), **open upstream** (upstream PR open, not released), **dropped, upstream has it** (in the upstream release named), **NB only** (not for upstream).

## To carry from the previous line (nb/1.6.3)

Checklist from the previous line's NB-PATCHES.md. For each row: carry it by pull request into this line (and add its row above), or mark it dropped with the upstream release that contains it.

From `nb/1.6.3` (its NB-PATCHES.md):

- [ ] (to do) dependency bumps msgpack, setuptools, urllib3 (upstream —, was: to carry (open))

## Before the first merge

- [ ] `tests` and `PostgreSQL Integration Tests` pass on this line's first PR (upstream code only).
- [ ] This line's `.github/workflows/` compared with nb-tools `docs/allowed-workflows.txt`; any workflow not on the list reported (the weekly check reports it too).
