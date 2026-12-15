# Release lines: how our ACA-Py is built and released (AWS-196)

Design: `devops-guardrails` `reports/eapi/implementation-design/ACAPY-build-and-release.md`. Upstream: `digital-credential-frameworks/acapy` (formerly `openwallet-foundation/acapy`; we never rely on the redirect).

## Branches

| Branch | What | Protection (nb-devops, `terraform/services/github/aries-cloudagent-python.tf`) |
|---|---|---|
| `nb-tools` (default) | Our workflows, templates, scripts, docs. No upstream code | PR with 1 approval, no deletion, no force-push, no bypass |
| `main` | **Frozen** at `cd6d1ca` (29 Jun 2026); not used by the pipeline. A sync would run upstream's push workflows (docs/WORKFLOWS.md) | `freeze-main`: no pushes, no "Sync fork", no deletion, no force-push, no bypass. To sync again, remove the ruleset by pull request |
| `nb/<X.Y.Z>` | A release line: upstream's fixed release `X.Y.Z` plus our fixes. Moving `*-lts` releases and upstream's `main` are refused (an exception needs owner, reason and end date) | PR with 1 approval, `tests` + `PostgreSQL Integration Tests` required, no deletion, no force-push, no bypass; only admins can create |

## Starting a line

1. **Run "Start release line"** (Actions, on `nb-tools`). It proposes the newest upstream release; type another released tag to override. A ref that isn't a release (upstream's development branch) needs an exception: owner, reason and end date. The run summary and an issue show the next steps.
2. **An admin creates `nb/<tag>`** at exactly the release's commit, with the commands from step 1: fetch upstream's tag into a local clone, check the commit, `git push origin <commit>:refs/heads/nb/<tag>`. If GitHub refuses it (the pull-request rule on `nb/*`), nothing is created; then nb-devops excludes that one branch name from `protect-nb-lines`, the admin pushes again, and the exclusion is removed before step 3 (nb-devops #191).
3. **A person runs `scripts/start-line.sh nb/<tag>`** from an `nb-tools` checkout. It opens the line's first PR with the build workflows, `NB-PATCHES.md`, `.trivyignore.yaml` and `.nb/line.env`. (A workflow can't do it: `GITHUB_TOKEN` may not add files under `.github/workflows`.)
4. **Carry our fixes**, one PR each, each with its row in `NB-PATCHES.md` (checklist from the previous line).

## What a merge builds

`nb-build-push.yml` on every push to `nb/*`:

- Checks that the line's upstream commit is an ancestor of the merged commit; stops if not.
- **Tags:** `<upstream-version>-nb.<N>` and the full commit ID. `N` is the number of first-parent commits since the upstream commit (needs the full history: `fetch-depth: 0`). A rebase merge of several commits raises `N` by more than 1; numbers can be skipped, never reused.
- **Build once** with upstream's `docker/Dockerfile` and its build arguments (`python_version` from that release's `publish.yml`, `acapy_version` = the release), the **standard** variant (no BBS) for **linux/amd64** (all EAPI servers are x86_64). The EAPI team (Vivek) confirms that no agent uses BBS; the answer is recorded in each line's `NB-PATCHES.md`.
- **Scan the built image** with Trivy, blocking on HIGH and CRITICAL. Exceptions are in `.trivyignore.yaml`, each with a `statement` (why) and `expired_at`; an expired exception fails the build again.
- **SBOM** (CycloneDX) kept with the run as an artifact for 90 days. Keeping it in ECR next to the image is a later item.
- **Labels:** commit, source, created, version, the build run's link, the upstream release.
- **Push** with OIDC to ECR `eapi/acapy` (NB Central `728138073500`, ca-central-1); only this workflow on `nb/*` can (push role `eapi-acapy-image-push`). The pushed manifest's config digest must equal the scanned image ID, or the run fails. The digest is in the run summary.
- **Every merge gets its image.** Concurrency is per commit: a per-branch group would keep only one waiting run and drop the builds of merges in between.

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
