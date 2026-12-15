# Workflows in the ACA-Py fork (AWS-196)

Nothing is turned off by hand. Upstream's unwanted workflows can't run because of three settings in code (nb-devops `terraform/services/github/aries-cloudagent-python.tf`), together with their own triggers:

- **`nb-tools` is the default branch** (#192). Scheduled workflows and `workflow_run` workflows run only from the default branch's files, and `nb-tools` holds only ours.
- **`main` is frozen** (ruleset `freeze-main`, #193): no pushes, no "Sync fork". A push to `main` would run upstream's `publish-docs`, `scorecard`, `snyk`, `sonar-merge-main` and CodeQL. `main` stays at `cd6d1ca` (29 Jun 2026) and isn't used by the pipeline.
- **Lines are named `nb/<X.Y.Z>`**, which doesn't match upstream's push filters (`main`, `docs-v*`, `**.lts`).

We create no GitHub releases in the fork, so `release` workflows don't run either. (Since #192 the workflows API lists 0 workflows and shows upstream's as `deleted`, so `gh workflow disable` wasn't used.)

`weekly-checks.yml` (job `workflow-allowlist-check`) lists the workflow files on `nb-tools` and on every `nb/*` line each week and reports any file that isn't in `docs/allowed-workflows.txt`, so a new upstream workflow on a new line is seen before it matters.

## Upstream's 16 workflow files (on each `nb/*` line, as released; triggers from 1.6.3)

| File | Triggers | On `nb/*` lines | Why |
|---|---|---|---|
| `pr-tests.yml` | pull_request (all) | **runs** | Wanted: its jobs `tests` and `PostgreSQL Integration Tests` are required checks on `nb/*` (`protect-nb-lines`) |
| `codeql.yml` | push (all), pull_request (all), schedule | **runs** on push | Wanted: code scanning of merged code (its pull-request job runs only in upstream's repository; schedule: default branch only) |
| `format.yml` | pull_request (`main`, `1.6.lts`) | can't run | Branch filter; `tests` runs ruff on `nb/*` anyway |
| `bdd-integration-tests.yml` | pull_request (`main`), schedule | can't run | Branch filter; schedule: default branch only |
| `bdd-interop-tests.yml` | pull_request (`main`), schedule | can't run | As above |
| `scenario-integration-tests.yml` | pull_request (`1.6.lts`), schedule | can't run | As above |
| `pip-audit.yml` | workflow_dispatch | can be started by hand | Manual only (from the default branch, which doesn't have it); harmless |
| `nightly.yml` | schedule | can't run | Default branch only |
| `publish.yml` | release | can't run | No releases in the fork |
| `pythonpublish.yml` | release | can't run | No releases in the fork |
| `tag-recreate-lts.yml` | workflow_run (Publish) | can't run | `workflow_run`: default branch only (and Publish never runs) |
| `sonar-pr.yml` | workflow_run (PR Tests) | can't run | `workflow_run`: default branch only |
| `scorecard.yml` | push (`main`), schedule | can't run | `main` frozen; schedule: default branch only |
| `sonar-merge-main.yml` | push (`main`) | can't run | `main` frozen |
| `publish-docs.yml` | push (`main`, `docs-v*`) | can't run | `main` frozen; we create no `docs-v*` branches |
| `snyk.yml` | push (`main`, `**.lts`) | can't run | `main` frozen; `nb/<X.Y.Z>` doesn't match `**.lts` |

**Checkpoint:** since #192, `pr-tests.yml` shows as `deleted` in the workflows API. Pull-request workflows still run from the PR's base branch, so `tests` and `PostgreSQL Integration Tests` must report on the first PR into the first line. If they don't, every PR into `nb/*` is blocked: stop and report to the review; don't remove the required checks without a review.

## Ours

| File | Where | What |
|---|---|---|
| `weekly-checks.yml` | `nb-tools` | Weekly: new fixed upstream releases and security fixes; workflow files on `nb-tools` and every line against the list; issues in this repository; report only |
| `start-release-line.yml` | `nb-tools` | Manual: proposes the upstream release, prints the admin's branch-creation commands and the carry-over checklist |
| `nb-build-push.yml` | each `nb/*` line | Merges: build, Trivy, SBOM, push to ECR `eapi/acapy` (OIDC, NB Central) |
| `nb-pr-check.yml` | each `nb/*` line | Pull requests: build, Trivy, secret scan; no push; job `nb-build-check` |

## Repository settings by hand (not in code: the repository isn't imported)

| Date | Who | Change | How |
|---|---|---|---|
| (before the first weekly run) | Subhasis | Turn on Issues (the weekly checks and "start release line" report there) | Settings → General → Features → Issues, or `gh api -X PATCH repos/Northern-Block/aries-cloudagent-python -F has_issues=true` |

Each change gets a row here (date, who) by pull request into `nb-tools`. Pages stays off (`has_pages: false`).
