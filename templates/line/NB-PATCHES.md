# NB-PATCHES: fixes carried on @@LINE@@

**Upstream:** `@@UPSTREAM_REPOSITORY@@` release `@@UPSTREAM_TAG@@` (commit `@@UPSTREAM_COMMIT@@`) · **Line created:** @@DATE@@ · **Image variant:** standard (no BBS), linux/amd64 (AWS-196 decision d; EAPI team to confirm that no agent uses BBS: @@BBS_CONFIRMATION@@)@@EXCEPTION@@

One row per fix we carry on this line, added in the same pull request as the fix. Every NB commit on the line (after the upstream commit above) belongs to a row. A fix that upstream has merged into a release is dropped from the next line (status "dropped, upstream has it").

| Our PR | Upstream PR | Status | Upstream release that contains it | Notes |
|---|---|---|---|---|
| (this line's first PR: build workflow, NB-PATCHES.md) | — | NB only (pipeline) | — | `nb-build-push.yml`, `nb-pr-check.yml`, `.github/actions/nb-build`, `.trivyignore.yaml`, `.nb/line.env` |

Status values: **carried** (our fix, also proposed upstream), **open upstream** (upstream PR open, not released), **dropped, upstream has it** (in the upstream release named), **NB only** (not for upstream).

## To carry from the previous line (@@PREVIOUS_LINE@@)

Checklist from the previous line's NB-PATCHES.md. For each row: carry it by pull request into this line (and add its row above), or mark it dropped with the upstream release that contains it.

@@CHECKLIST@@

## Before the first merge

- [ ] `tests` and `PostgreSQL Integration Tests` pass on this line's first PR (upstream code only).
- [ ] This line's `.github/workflows/` compared with nb-tools `docs/allowed-workflows.txt`; any workflow not on the list reported (the weekly check reports it too).
