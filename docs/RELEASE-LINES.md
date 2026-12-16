# Release lines: how our ACA-Py is built and released (AWS-196)

Design: `devops-guardrails` `reports/eapi/implementation-design/ACAPY-build-and-release.md`. Upstream: `digital-credential-frameworks/acapy` (formerly `openwallet-foundation/acapy`; we never rely on the redirect).

**Developers own this process end to end** (decision Subhasis, 16 Dec): they start lines, review each other's changes (1 approval from another developer), and promote and deploy the images. Accepted risk: whoever creates an `nb/*` branch controls its builds until a reviewer notices, so any writer can put an unreviewed image into `eapi/acapy`; it can't reach a server without a reviewed `acapy-image.json` PR (see "Using an image").

## Branches

| Branch | What | Protection (nb-devops, `terraform/services/github/aries-cloudagent-python.tf`) |
|---|---|---|
| `nb-tools` (default) | Our workflows, templates, scripts, docs. No upstream code | PR required with **0 approvals** (GH-047 interim: Subhasis merges after the review, nb-devops #194), no deletion, no force-push, no bypass |
| `main` | **Frozen** at `cd6d1ca` (29 Jun 2026); not used by the pipeline. A sync would run upstream's push workflows (docs/WORKFLOWS.md) | `freeze-main`: no pushes, no "Sync fork", no deletion, no force-push, no bypass. To sync again, remove the ruleset by pull request |
| `nb/<X.Y.Z>` | A release line: upstream's fixed release `X.Y.Z` plus our fixes. Moving `*-lts` releases and upstream's `main` are refused (an exception needs owner, reason and end date) | PR required with **1 approval from another developer** (peer review; the author can't approve; since 16 Dec, nb-devops #196), `tests` + `PostgreSQL Integration Tests` required, no deletion, no force-push, no bypass; any developer can create |

## Starting a line

1. **Run "Start release line"** (Actions, on `nb-tools`). It proposes the newest upstream release; type another released tag to override. A ref that isn't a release (upstream's development branch) needs an exception: owner, reason and end date. The run summary and an issue show the next steps.
2. **A developer creates `nb/<tag>`** at exactly the release's commit, with the commands from step 1: fetch upstream's tag into a local clone, check the commit, `git push origin <commit>:refs/heads/nb/<tag>`. The push adds no commits to the line's history, but it uploads upstream's objects the fork doesn't hold yet, so it can take a while. The pull-request rule on `nb/*` doesn't block creation: `nb/1.6.3` was created this way on 16 Dec under `protect-nb-lines`, which has no bypass.
3. **A person runs `scripts/start-line.sh nb/<tag>`** from an `nb-tools` checkout (for an exception line, also the owner and end date: `scripts/start-line.sh nb/<ref>-exception-<date> "<owner>" <YYYY-MM-DD>`). It opens the line's first PR with the build workflows, `NB-PATCHES.md`, `.trivyignore.yaml` and `.nb/line.env`. (A workflow can't do it: `GITHUB_TOKEN` may not add files under `.github/workflows`.) For an exception line, `.nb/line.env` holds the owner and end date, and the build refuses to run after that date.
4. **Carry our fixes**, one PR each (1 approval from another developer), each with its row in `NB-PATCHES.md`. The checklist comes from the **previous line**: the newest `nb/X.Y.Z`, same `X.Y` series first (a `1.6.4` line carries from `1.6.3`, not from `1.8.0`) — **unless that series is missing functionality a newer series already has natively** (see "Picking which release to carry forward" below). For the **first line** there is none, so it lists the NB commits of the legacy branches against their upstream base: `nb/1.6-lts` (what staging and Cornerstone production run), `nb/main-sync` (newer work) and `fix/dif-pe-ed25519-2020-and-vcdm2-presentation-context` (the branch named for the next build; on 15 Dec it had no commits that upstream `main` lacks).

**Expect the first image build to fail** on HIGH or CRITICAL findings **that have a fix**: packages in upstream's base image that Debian has fixed but the published base image doesn't have yet, and Python packages pinned by upstream's lock file. That's the scan working: the line's first PR (or a follow-up) fixes them or adds `.trivyignore.yaml` entries, each with a `statement` (who decided, when, why) and an `expired_at`, by reviewed pull request. Findings without a fix (affected, fix deferred, won't fix; on `nb/1.6.3` 222 of 236) don't fail the build: they are listed in the run summary. **`.trivyignore.yaml` never carries over between lines** (each line's first PR starts with an empty list from the template) — expect the same findings to reappear on a new line and need fresh entries, even when the reasoning and dates are identical to an existing line's.

## Picking which release to carry forward

"Newest release, same `X.Y` series" is the default, but check it against **what staging and Cornerstone production actually run today** before committing to a line: if an older NB branch (e.g. `nb/1.6-lts`) has fixes that haven't landed in the series you're about to build on, promoting that line's image would be a **regression** for whoever runs it today. Two ways to avoid that:

- **Carry the missing fixes onto the line you picked.** Safe default, more PRs.
- **Pick a later series that already has them natively**, if one exists. Fewer PRs, but means abandoning any work already started on the first line (close its PRs, pointing at the replacement; see the worked example below).

This is a product/release call (which fixes matter, which servers can tolerate which gap), not a purely technical one — raise it rather than deciding alone.

## Auditing what to carry (don't trust branch names or titles)

Before opening a single "carry fix" PR, check **by commit ancestry, not commit titles**, which NB fixes are already in current upstream and which aren't — our old branches (`nb/1.6-lts`, `nb/main-sync`, assorted `fix/...` topic branches) accumulate duplicate attempts, abandoned experiments, and fixes that *did* land upstream but under a different commit hash (squashed, rebased, or folded into a larger upstream PR), so a title match or a stale checklist isn't enough:

```bash
# Does upstream/main already contain this exact commit (fast-forwarded, not rebased)?
git branch --remotes --contains <commit> | grep upstream

# Same fix, different hash (squash/rebase on the way upstream)? Search by content, not title:
git log --oneline --remotes=upstream --grep="<distinctive phrase from the commit message>" -i

# Confirm a candidate match is really the same change before trusting it:
git diff <our-commit> <candidate-upstream-commit> -- <the file(s) it touches>

# Which specific upstream release actually contains it (not just "upstream/main")?
git merge-base --is-ancestor <commit> <release-tag>
```

A fix can be an ancestor of `upstream/main` while still being **absent from the release tag your line is built from** — `main` moves past every release. Check both: "is it upstream at all" and "is it in *this line's* upstream base."

Also audit **every NB branch that still exists**, not just the ones a checklist already names: a fix can exist only on an old topic branch nobody wrote down (this is how the OOB connection-reuse liveness fix below was found — it wasn't on any `NB-PATCHES.md` before 16 Dec).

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

**Flaky upstream test:** `test_sign_dropped_attribute_exception` (`acapy_agent/messaging/jsonld/tests/test_credential.py`, in the required `tests` check) fetches a remote JSON-LD context, so a network error can fail it (seen on #12, 16 Dec). Re-run the failed job; don't skip the test or remove the check.

## Worked example (16 Dec 2026): nb/1.6.3 → nb/1.8.0

A full cycle, as it actually happened, kept here so the next one goes faster:

1. **Audited every NB branch** (`nb/1.6-lts`, `nb/main-sync`, every `fix/...` topic branch, plus the branch named for the "next build") against current `upstream/main` by commit ancestry (see "Auditing what to carry" above). Of the ~14 fixes anyone had ever tracked, confirmed 8 already landed upstream and found 1 more nobody had tracked at all.
2. **Started `nb/1.6.3`** (the then-current LTS) and opened a PR carrying the 7 confirmed-outstanding fixes plus the newly found one. It passed review and `tests`/`PostgreSQL Integration Tests`, but failed `nb-build-check` on real issues worth noting:
   - Ruff lint findings pre-existing in the ported code (never linted against current rules until this PR's CI actually ran against the full line).
   - Two genuine regressions in the ported fixes themselves, not CI flakes: a test fixture that didn't account for a newly-always-serialized field, and a route handler that 400'd a valid request because an eagerly-added lookup didn't handle "not found" the way the rest of the function already did. Both needed real code fixes, not just a re-run.
   - A new HIGH/fixable Debian-base-image CVE not yet in `.trivyignore.yaml` (expected to recur; see above) — needed a reviewed exception PR.
3. **Found a release-parity problem** only by checking what production actually runs: `nb/1.6-lts` (what staging and Cornerstone prod run today) has self-issuance/OOB and JSONPath fixes that are in upstream's `1.8.0` but not in the `1.6.3` tag. Promoting a `1.6.3`-based image as-is would have been a regression for those two features.
4. **Switched to `nb/1.8.0`** instead of carrying those 3 fixes onto `1.6.3` by hand (see "Picking which release to carry forward" above): started the line the normal way (steps 1–3 above), closed the `nb/1.6.3` fix-carrying PR pointing reviewers at the new one, carried the same 7+1 fixes (cherry-picked cleanly, zero conflicts — they're independent of the 3 natively-present ones) onto `nb/1.8.0`, and re-added the same `.trivyignore.yaml` exceptions (new line, so they don't carry over automatically).
5. **First working image**: `1.8.0-nb.2` in `eapi/acapy`, scanned clean, built only by the pipeline. Still open at that point: the dependency-bump PR (clears 5 of the accepted Trivy findings) and promoting the digest through `acapy-image.json`.

Net effect: don't assume the newest-release/same-series default is right without checking it against what's actually running in production, and don't assume an old checklist is complete — both checks changed the outcome here.

## Using an image

The digest goes into EAPI's `apps/agent/deploy/acapy-image.json` (`orbit-enterpriseapi-internal`) by pull request: dev first, then QA, staging, Cornerstone production. Nobody builds or pushes images by hand.

**The reviewer of an `acapy-image.json` PR checks, by hand:** open the digest's build run (the link is in the "ACA-Py image pushed" run summary) and check that it ran on a merge commit of an approved PR on a release line (`nb/X.Y.Z`). The image's labels are not proof: the branch that builds the image also writes them.

## Contributing a fix upstream (design step 5)

Each fix is also proposed to upstream, on a `fix/…` branch based on **upstream's `main` fetched directly from `digital-credential-frameworks/acapy`**, not on this fork's `main` (frozen, months behind):

```bash
git fetch https://github.com/digital-credential-frameworks/acapy.git main
git switch -c fix/<short-name> FETCH_HEAD
```

Apply the fix, push the `fix/…` branch to this fork, and open the pull request against `digital-credential-frameworks/acapy` `main`. When upstream releases it, the next line marks the fix "dropped, upstream has it" in `NB-PATCHES.md`.
