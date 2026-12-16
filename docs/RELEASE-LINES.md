# Release lines: how our ACA-Py is built and released (AWS-196)

Design: `devops-guardrails` `reports/eapi/implementation-design/ACAPY-build-and-release.md`. Upstream: `digital-credential-frameworks/acapy` (formerly `openwallet-foundation/acapy`; we never rely on the redirect).

## Branches

| Branch | What | Protection (nb-devops, `terraform/services/github/aries-cloudagent-python.tf`) |
|---|---|---|
| `nb-tools` (default) | Our workflows, templates, scripts, docs. No upstream code | PR required with **0 approvals** (GH-047 interim: Subhasis merges after the review, nb-devops #194), no deletion, no force-push, no bypass |
| `main` | **Frozen** at `cd6d1ca` (29 Jun 2026); not used by the pipeline. A sync would run upstream's push workflows (docs/WORKFLOWS.md) | `freeze-main`: no pushes, no "Sync fork", no deletion, no force-push, no bypass. To sync again, remove the ruleset by pull request |
| `nb/<X.Y.Z>` | A release line: upstream's fixed release `X.Y.Z` plus our fixes. Moving `*-lts` releases and upstream's `main` are refused (an exception needs owner, reason and end date) | PR required with **0 approvals since 16 Dec (nb-devops #195)** (GH-047 interim: Subhasis merges after the review), `tests` + `PostgreSQL Integration Tests` required, no deletion, no force-push, no bypass; only admins can create |

## Starting a line

1. **Run "Start release line"** (Actions, on `nb-tools`). It proposes the newest upstream release; type another released tag to override. A ref that isn't a release (upstream's development branch) needs an exception: owner, reason and end date. The run summary and an issue show the next steps.
2. **An admin creates `nb/<tag>`** at exactly the release's commit, with the commands from step 1: fetch upstream's tag into a local clone, check the commit, `git push origin <commit>:refs/heads/nb/<tag>`. The push adds no commits to the line's history, but it uploads upstream's objects the fork doesn't hold yet, so it can take a while. If GitHub refuses it (the pull-request rule on `nb/*`), nothing is created; then nb-devops excludes that one branch name from `protect-nb-lines`, the admin pushes again, and the exclusion is removed before step 3 (nb-devops #191).
3. **A person runs `scripts/start-line.sh nb/<tag>`** from an `nb-tools` checkout (for an exception line, also the owner and end date: `scripts/start-line.sh nb/<ref>-exception-<date> "<owner>" <YYYY-MM-DD>`). It opens the line's first PR with the build workflows, `NB-PATCHES.md`, `.trivyignore.yaml` and `.nb/line.env`. (A workflow can't do it: `GITHUB_TOKEN` may not add files under `.github/workflows`.) For an exception line, `.nb/line.env` holds the owner and end date, and the build refuses to run after that date.
4. **Carry our fixes**, one PR each (0 approvals; reviewed before merge), each with its row in `NB-PATCHES.md`. The checklist comes from the **previous line**: the newest `nb/X.Y.Z`, same `X.Y` series first (a `1.6.4` line carries from `1.6.3`, not from `1.8.0`). For the **first line** there is none, so it lists the NB commits of the legacy branches against their upstream base: `nb/1.6-lts` (what staging and Cornerstone production run), `nb/main-sync` (newer work) and `fix/dif-pe-ed25519-2020-and-vcdm2-presentation-context` (the branch named for the next build; on 15 Dec it had no commits that upstream `main` lacks).

**Expect the first image build to fail** on HIGH or CRITICAL findings **that have a fix**: packages in upstream's base image that Debian has fixed but the published base image doesn't have yet, and Python packages pinned by upstream's lock file. That's the scan working: the line's first PR (or a follow-up) fixes them or adds `.trivyignore.yaml` entries, each with a `statement` (who decided, when, why) and an `expired_at`, by reviewed pull request. Findings without a fix (affected, fix deferred, won't fix; on `nb/1.6.3` 222 of 236) don't fail the build: they are listed in the run summary.

## What a merge builds

`nb-build-push.yml` on every push to `nb/*`:

- Checks that the line's upstream commit is an ancestor of the merged commit; stops if not.
- **Tags:** `<upstream-version>-nb.<N>` and the full commit ID. `N` is the number of first-parent commits since the upstream commit (needs the full history: `fetch-depth: 0`). A rebase merge of several commits raises `N` by more than 1; numbers can be skipped, never reused.
- **Build once** with upstream's `docker/Dockerfile` and its build arguments (`python_version` from that release's `publish.yml`, `acapy_version` = the release), the **standard** variant (no BBS) for **linux/amd64** (all EAPI servers are x86_64). Confirmed: no agent uses BBS (Subhasis, 2026-12-15); recorded in each line's `NB-PATCHES.md`.
- **Scan the built image** with Trivy. **Scan rule (decision Subhasis, 16 Dec): block only on HIGH/CRITICAL findings that have a fix.** The blocking scan uses `--ignore-unfixed`. A non-blocking report scan runs first and writes the counts to the run summary: "N fixable blocking, M without a fix, reported only (K accepted in `.trivyignore.yaml`)", with counts by type and status and the list of fixable findings; it never fails the job ("unknown" if it can't count). Exceptions are in `.trivyignore.yaml`, for fixable findings only, each with a `statement` (why) and `expired_at`; an expired exception fails the build again.
- **SBOM** (CycloneDX) kept with the run as an artifact for 90 days. Keeping it in ECR next to the image is a later item.
- **Labels:** commit, source, created, version, the build run's link, the upstream release.
- **One image manifest**, no index: built with `--provenance=false --sbom=false`, so ECR's "untagged after 1 day" rule can't expire part of an image. The run fails if the pushed media type isn't a single image manifest.
- **Push** with OIDC to ECR `eapi/acapy` (NB Central `728138073500`, ca-central-1); only this workflow on `nb/*` can (push role `eapi-acapy-image-push`). The pushed image must be the scanned image (config digest, or manifest digest with Docker's containerd image store), or the run fails. The digest and media type are in the run summary.
- **Every merge gets its image.** Concurrency is per commit: a per-branch group would keep only one waiting run and drop the builds of merges in between.
- **Not bit-for-bit reproducible (accepted for now):** upstream's `docker/Dockerfile` names its base images by tag, not digest, so a rebuild of the same commit can differ. The pushed digest is what counts, and it is what the scan saw.
- **A run that stopped half-way through the push** (version tag pushed, commit tag not) can't simply be re-run: the re-run stops on "tag exists", because tags are immutable. The image is complete under its version tag: **leave the commit tag out**. The version tag names the image, and the run summary and digest are what EAPI pins. (Nobody can add the tag by hand: the repository policy denies `ecr:PutImage` to every principal except the build role, admins included.)

Pull requests into `nb/*` run `nb-pr-check.yml` (job `nb-build-check`): the same build and scan, plus a secret scan of the source, with no push and no AWS access.

## Using an image

The digest goes into EAPI's `apps/agent/deploy/acapy-image.json` (`orbit-enterpriseapi-internal`) by pull request: dev first, then QA, staging, Cornerstone production. Nobody builds or pushes images by hand.

## Contributing a fix upstream (design step 5)

Each fix is also proposed to upstream, on a `fix/…` branch based on **upstream's `main` fetched directly from `digital-credential-frameworks/acapy`**, not on this fork's `main` (frozen, months behind):

```bash
git fetch https://github.com/digital-credential-frameworks/acapy.git main
git switch -c fix/<short-name> FETCH_HEAD
```

Apply the fix, push the `fix/…` branch to this fork, and open the pull request against `digital-credential-frameworks/acapy` `main`. When upstream releases it, the next line marks the fix "dropped, upstream has it" in `NB-PATCHES.md`.
