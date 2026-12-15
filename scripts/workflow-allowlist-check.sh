#!/usr/bin/env bash
# Weekly workflow allowlist check (AWS-196): lists the workflow files on nb-tools and on every nb/* line
# (contents API) and reports any file that isn't in docs/allowed-workflows.txt for that kind of branch, and
# any of our own files that is missing. Report only: nothing is changed. (The workflows API can't be used:
# with nb-tools as the default branch it lists 0 workflows and shows upstream's as "deleted".)
# main isn't checked: it is frozen (nb-devops ruleset freeze-main) and its workflows can't be triggered.
set -euo pipefail
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/lib.sh"

ALLOW="$(dirname "$0")/../docs/allowed-workflows.txt"
TMP=$(mktemp -d)
grep -vE '^\s*(#|$)' "$ALLOW" | awk '{print $1 " " $2}' > "$TMP/allowed"

files_on() {  # files_on BRANCH: workflow file names on that branch (none if the folder is missing)
  local out  # gh api prints a 404's JSON body on stdout, so keep the output only when the call succeeds
  if out=$(gh api "repos/$REPO/contents/.github/workflows?ref=$1" --jq '.[] | select(.type == "file") | .name' 2>/dev/null); then
    printf '%s\n' "$out"
  fi
}

has_file() {  # has_file BRANCH PATH: true if the file exists on that branch
  gh api "repos/$REPO/contents/$2?ref=$1" --jq .name > /dev/null 2>&1
}

findings=0
{
  echo "Workflow files that differ from \`docs/allowed-workflows.txt\` (nb-tools), checked $(date -u +%Y-%m-%d)."
  echo "A new upstream workflow on a line: check its triggers (docs/WORKFLOWS.md), then add it to the list by pull request, or remove it from the line by pull request."
  echo ""
  echo "| Branch | File | Finding |"
  echo "|---|---|---|"
} > "$TMP/body"

check_branch() {  # check_BRANCH KIND
  local branch="$1" kind="$2" f
  files_on "$branch" | sort > "$TMP/present"
  while read -r f; do
    [ -z "$f" ] && continue
    if ! grep -qxF "$kind $f" "$TMP/allowed"; then
      echo "| \`$branch\` | \`$f\` | not on the list |" >> "$TMP/body"; findings=$((findings + 1))
    fi
  done < "$TMP/present"
}

check_branch nb-tools nb-tools
while read -r f; do
  if ! grep -qxF "$f" "$TMP/present"; then
    echo "| \`nb-tools\` | \`$f\` | missing |" >> "$TMP/body"; findings=$((findings + 1))
  fi
done < <(awk '$1 == "nb-tools" {print $2}' "$TMP/allowed")

# Only release lines (nb/X.Y.Z) and exception lines (nb/*-exception-*) are checked. Older nb/* branches are
# legacy: named once in the report, not checked (they carry older upstream files and are archived once the
# new line carries their fixes), so the findings issue can close.
gh api "repos/$REPO/branches" --paginate --jq '.[].name | select(startswith("nb/"))' > "$TMP/all-nb"
grep -E "$LINE_RE|^nb/.+-exception-[0-9]+$" "$TMP/all-nb" > "$TMP/lines" || true
# shellcheck disable=SC2016  # the backticks are Markdown, not command substitution
LEGACY=$(grep -vE "$LINE_RE|^nb/.+-exception-[0-9]+$" "$TMP/all-nb" | sed 's/.*/`&`/' | paste -sd, - | sed 's/,/, /g' || true)
while read -r line; do
  check_branch "$line" line
  # Lines started by scripts/start-line.sh carry our build workflows once their first PR is merged
  if grep -qxF nb-build-push.yml "$TMP/present" || has_file "$line" .nb/line.env; then
    for f in nb-build-push.yml nb-pr-check.yml pr-tests.yml; do
      if ! grep -qxF "$f" "$TMP/present"; then
        echo "| \`$line\` | \`$f\` | missing (required checks or the build depend on it) |" >> "$TMP/body"; findings=$((findings + 1))
      fi
    done
  fi
done < "$TMP/lines"

if [ -n "$LEGACY" ]; then
  printf '\nLegacy, not checked, archived after the new line carries their fixes: %s\n' "$LEGACY" >> "$TMP/body"
fi
summary "## Workflow allowlist check ($(date -u +%Y-%m-%d)): $findings finding(s)"
if [ -n "$LEGACY" ]; then summary "Legacy, not checked, archived after the new line carries their fixes: $LEGACY"; fi
TITLE="Workflow allowlist check: findings"
if [ "$findings" -gt 0 ]; then
  cat "$TMP/body" >> "${GITHUB_STEP_SUMMARY:-/dev/stdout}"
  if [ "${DRY_RUN:-0}" != "1" ] && ! issues_enabled; then
    echo "::error::Issues are turned off in $REPO, so this check can't report. Turn them on (docs/WORKFLOWS.md)."
    exit 1
  fi
  upsert_issue "$TITLE" "$TMP/body"
else
  close_issue "$TITLE" "All workflow files match docs/allowed-workflows.txt ($(date -u +%Y-%m-%d))."
fi
