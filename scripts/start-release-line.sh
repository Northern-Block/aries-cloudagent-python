#!/usr/bin/env bash
# "Start release line" (AWS-196), run by the workflow of the same name on nb-tools.
# Picks the upstream release (the newest by default; only released tags, never a draft or pre-release),
# resolves its commit, and prints for an admin the commands that create nb/<tag> at exactly that commit,
# then opens an issue with those commands and the checklist from the previous line's NB-PATCHES.md.
# It creates no branch: only repository admins can create nb/* (ruleset restrict-nb-creation).
#
# Inputs (environment): TAG (empty = newest release), EXCEPTION_OWNER, EXCEPTION_REASON, EXCEPTION_END.
# A ref that isn't a release (e.g. upstream's development branch) is refused unless all three exception
# inputs are given and EXCEPTION_END (YYYY-MM-DD) is today or later.
set -euo pipefail
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/lib.sh"

TAG="${TAG:-}"
if [ -n "$TAG" ] && ! [[ "$TAG" =~ ^[0-9A-Za-z][0-9A-Za-z._-]{0,63}$ ]]; then
  echo "::error::'$TAG' isn't a valid tag or ref name."; exit 1
fi

# Newest fixed release by publication date (moving -lts releases excluded). Upstream maintains several
# series (e.g. 1.8.x and the 1.6 LTS), so the newest by date isn't always the highest version: all recent
# fixed releases are listed in the summary for the person to choose.
REL_FILE=$(mktemp); fixed_releases > "$REL_FILE"
NEWEST=$(head -1 "$REL_FILE" | cut -f1)
[ -z "$TAG" ] && TAG="$NEWEST"

EXCEPTION=""
if [[ "$TAG" =~ $RELEASE_RE ]] && REL=$(gh api "repos/$UPSTREAM/releases/tags/$TAG" --jq '[.draft, .prerelease] | @tsv' 2>/dev/null) && [ "$REL" = $'false\tfalse' ]; then
  COMMIT=$(resolve_commit "$UPSTREAM" "$TAG")
  LINE="nb/$TAG"
else
  if [ -z "${EXCEPTION_OWNER:-}" ] || [ -z "${EXCEPTION_REASON:-}" ] || [ -z "${EXCEPTION_END:-}" ]; then
    echo "::error::'$TAG' is not a fixed upstream release X.Y.Z (newest: $NEWEST; moving tags like 1.6-lts don't count). A line from anything else needs a named exception: exception_owner, exception_reason and exception_end."
    exit 1
  fi
  if ! [[ "$EXCEPTION_END" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || [[ "$EXCEPTION_END" < "$(date -u +%Y-%m-%d)" ]]; then
    echo "::error::exception_end must be a date (YYYY-MM-DD), today or later."; exit 1
  fi
  COMMIT=$(gh api "repos/$UPSTREAM/commits/$TAG" --jq .sha)
  LINE="nb/$TAG-exception-$(date -u +%Y%m%d)"
  EXCEPTION="Exception: not an upstream release. Owner $EXCEPTION_OWNER; reason: $EXCEPTION_REASON; ends $EXCEPTION_END."
fi

if gh api "repos/$REPO/branches/$LINE" > /dev/null 2>&1; then
  echo "::error::$LINE already exists."; exit 1
fi

# Previous line: the newest existing nb/* branch (version order)
PREV=$(gh api "repos/$REPO/branches" --paginate --jq '.[].name | select(startswith("nb/"))' | sort -V | tail -1)
CHECKLIST="(no previous line)"
if [ -n "$PREV" ]; then
  if PATCHES=$(gh api "repos/$REPO/contents/NB-PATCHES.md?ref=$PREV" -H "Accept: application/vnd.github.raw" 2>/dev/null); then
    CHECKLIST=$(printf '%s\n' "$PATCHES" | awk -F'|' '/^\|/ && !/^\|[- ]*\|/ && !/Our PR/ && !/NB only \(pipeline\)/ { gsub(/^ +| +$/, "", $2); gsub(/^ +| +$/, "", $3); gsub(/^ +| +$/, "", $4); printf "- [ ] %s (upstream %s, was: %s)\n", $2, $3, $4 }')
    [ -z "$CHECKLIST" ] && CHECKLIST="(no fixes listed on $PREV)"
  else
    CHECKLIST="($PREV has no NB-PATCHES.md: list its NB commits with \`git log --first-parent <its upstream commit>..origin/$PREV\` and carry or drop each)"
  fi
fi

TMP=$(mktemp -d)
{
  echo "Start **\`$LINE\`** from \`$UPSTREAM\` \`$TAG\` at commit \`$COMMIT\`."
  echo ""
  echo "Recent fixed upstream releases (to choose another, run this workflow again with its tag):"
  head -6 "$REL_FILE" | awk -F'\t' '{ printf "- [%s](%s), %s\n", $1, $3, substr($2, 1, 10) }'
  [ -n "$EXCEPTION" ] && { echo ""; echo "**$EXCEPTION**"; }
  echo ""
  echo "### 1. An admin creates the branch (only repository admins can create nb/*)"
  echo ""
  echo "In an empty folder, with your own git login:"
  echo ""
  echo '```bash'
  echo "git clone --no-checkout https://github.com/$REPO.git acapy-fork"
  echo "cd acapy-fork"
  if [ -z "$EXCEPTION" ]; then
    echo "git fetch https://github.com/$UPSTREAM.git refs/tags/$TAG"
  else
    echo "git fetch https://github.com/$UPSTREAM.git $COMMIT"
  fi
  echo "git rev-parse 'FETCH_HEAD^{commit}'"
  echo "git push origin $COMMIT:refs/heads/$LINE"
  echo '```'
  echo ""
  echo "\`git rev-parse\` must print \`$COMMIT\`; if not, stop. The push creates the branch at exactly that commit; it adds no commits."
  echo ""
  echo "**If GitHub refuses the creation** because of the pull-request rule on nb/* (protect-nb-lines has no bypass), nothing is created. Then: a one-line nb-devops PR adds \`exclude = [\"refs/heads/$LINE\"]\` to protect-nb-lines and is applied; the admin repeats the push; the next nb-devops PR removes the exclusion and is applied before step 2 (nb-devops #191)."
  echo ""
  echo "### 2. A person opens the line's first PR"
  echo ""
  echo '```bash'
  echo "git clone --branch nb-tools https://github.com/$REPO.git nb-tools"
  echo "cd nb-tools"
  echo "scripts/start-line.sh $LINE"
  echo '```'
  echo ""
  echo "It adds \`nb-build-push.yml\`, \`nb-pr-check.yml\`, \`.github/actions/nb-build\`, \`NB-PATCHES.md\`, \`.trivyignore.yaml\` and \`.nb/line.env\` by pull request (1 approval, \`tests\` and \`PostgreSQL Integration Tests\` must pass)."
  echo ""
  echo "### 3. Carry our fixes from $PREV"
  echo ""
  echo "One pull request per fix into \`$LINE\`, each with its row in NB-PATCHES.md:"
  echo ""
  echo "$CHECKLIST"
} > "$TMP/body"

cat "$TMP/body" >> "${GITHUB_STEP_SUMMARY:-/dev/stdout}"
if [ "${DRY_RUN:-0}" != "1" ] && ! issues_enabled; then
  echo "::warning::Issues are turned off in $REPO; the steps are only in this run's summary."
  exit 0
fi
upsert_issue "Start release line $LINE" "$TMP/body"
