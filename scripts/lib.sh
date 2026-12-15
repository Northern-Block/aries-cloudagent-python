#!/usr/bin/env bash
# Shared helpers for the nb-tools scripts (AWS-196). Sourced, not run.
# Needs: gh (GH_TOKEN set in workflows), jq. DRY_RUN=1 prints issue changes instead of making them.

# Upstream's current name, never the old redirecting one (openwallet-foundation/acapy).
UPSTREAM="digital-credential-frameworks/acapy"
REPO="${GITHUB_REPOSITORY:-Northern-Block/aries-cloudagent-python}"
export UPSTREAM REPO

# Fixed releases only: X.Y.Z. Upstream also publishes moving "LTS" releases (1.6-lts, 1.3-lts) that are
# recreated on each LTS patch (tag-recreate-lts.yml); a line never starts from a moving tag.
RELEASE_RE='^[0-9]+\.[0-9]+\.[0-9]+$'
export RELEASE_RE

# fixed_releases: upstream's fixed releases (no drafts, pre-releases or moving tags), newest first:
# tag<TAB>published_at<TAB>url
fixed_releases() {
  gh api "repos/$UPSTREAM/releases?per_page=100" \
    --jq '.[] | select(.draft | not) | select(.prerelease | not) | [.tag_name, .published_at, .html_url] | @tsv' |
    awk -F'\t' -v re="$RELEASE_RE" '$1 ~ re' | sort -t$'\t' -k2,2r
}

summary() {
  printf '%s\n' "$*" >> "${GITHUB_STEP_SUMMARY:-/dev/stdout}"
}

issues_enabled() {
  [ "$(gh api "repos/$REPO" --jq .has_issues)" = "true" ]
}

# open_issue_number TITLE: number of the open issue with exactly this title, or empty.
open_issue_number() {
  gh issue list -R "$REPO" --state open --limit 200 --json number,title |
    jq -r --arg t "$1" '[.[] | select(.title == $t)][0].number // empty'
}

# any_issue_number TITLE: number of any issue (open or closed) with exactly this title, or empty.
any_issue_number() {
  gh issue list -R "$REPO" --state all --limit 500 --json number,title |
    jq -r --arg t "$1" '[.[] | select(.title == $t)][0].number // empty'
}

# upsert_issue TITLE BODY_FILE: create the issue, or update the open one with the same title.
upsert_issue() {
  local title="$1" body="$2" n
  if [ "${DRY_RUN:-0}" = "1" ]; then
    echo "DRY_RUN: would create or update issue \"$title\" with:"; cat "$body"; return 0
  fi
  n=$(open_issue_number "$title")
  if [ -n "$n" ]; then
    gh issue edit "$n" -R "$REPO" --body-file "$body" > /dev/null
    echo "Updated issue #$n: $title"
  else
    gh issue create -R "$REPO" --title "$title" --body-file "$body"
  fi
}

# create_issue_once TITLE BODY_FILE: create only if no issue (open or closed) has this title.
create_issue_once() {
  local title="$1" body="$2"
  if [ -n "$(any_issue_number "$title")" ]; then echo "Exists: $title"; return 0; fi
  if [ "${DRY_RUN:-0}" = "1" ]; then
    echo "DRY_RUN: would create issue \"$title\" with:"; cat "$body"; return 0
  fi
  gh issue create -R "$REPO" --title "$title" --body-file "$body"
}

# close_issue TITLE COMMENT: close the open issue with this title, if any.
close_issue() {
  local title="$1" comment="$2" n
  n=$(open_issue_number "$title")
  [ -z "$n" ] && return 0
  if [ "${DRY_RUN:-0}" = "1" ]; then echo "DRY_RUN: would close #$n \"$title\": $comment"; return 0; fi
  gh issue close "$n" -R "$REPO" --comment "$comment" > /dev/null
  echo "Closed issue #$n: $title"
}

# resolve_commit REPO TAG: the commit a tag points to (follows an annotated tag).
resolve_commit() {
  local o typ sha
  o=$(gh api "repos/$1/git/ref/tags/$2" --jq '.object.type + " " + .object.sha')
  typ=${o%% *}; sha=${o#* }
  if [ "$typ" = "tag" ]; then sha=$(gh api "repos/$1/git/tags/$sha" --jq .object.sha); fi
  printf '%s\n' "$sha"
}

# Legacy sources for the FIRST release line (review, 15 Dec): before nb/X.Y.Z lines existed, our fixes lived
# here. Each entry: <branch in this fork> <upstream branch it was based on> <note>.
LEGACY_SOURCES=(
  "nb/1.6-lts 1.6.lts what staging and Cornerstone production run"
  "nb/main-sync main newer work"
  "fix/dif-pe-ed25519-2020-and-vcdm2-presentation-context main the branch named for the next build"
)
LINE_RE='^nb/[0-9]+\.[0-9]+\.[0-9]+$'
export LINE_RE

# previous_line TARGET_LINE: the line to carry fixes from: the newest nb/X.Y.Z other than the target,
# preferring the target's X.Y series (a 1.6.4 line carries from 1.6.3, not from 1.8.0). Empty if none.
previous_line() {
  local target="$1" ver series lines same
  ver="${target#nb/}"; ver="${ver%%-exception-*}"
  lines=$(gh api "repos/$REPO/branches" --paginate --jq '.[].name' | grep -E "$LINE_RE" | grep -vxF "$target" | sort -V || true)
  [ -z "$lines" ] && return 0
  if [[ "$ver" =~ ^([0-9]+\.[0-9]+)\.[0-9]+$ ]]; then
    series="${BASH_REMATCH[1]}"
    same=$(printf '%s\n' "$lines" | grep -F "nb/$series." | tail -1 || true)
    if [ -n "$same" ]; then printf '%s\n' "$same"; return 0; fi
  fi
  printf '%s\n' "$lines" | tail -1
}

# carry_checklist TARGET_LINE: Markdown checklist of the fixes to carry onto the target line: the rows of the
# previous line's NB-PATCHES.md, or, for the first line, the NB commits of the legacy sources (commits on
# each branch that its upstream base doesn't have, merge commits left out).
carry_checklist() {
  local prev patches entry branch base note out
  prev=$(previous_line "$1")
  if [ -n "$prev" ]; then
    echo "From \`$prev\` (its NB-PATCHES.md):"
    echo ""
    if patches=$(gh api "repos/$REPO/contents/NB-PATCHES.md?ref=$prev" -H "Accept: application/vnd.github.raw" 2>/dev/null); then
      out=$(printf '%s\n' "$patches" | awk -F'|' '/^\|/ && !/^\|[- ]*\|/ && !/Our PR/ && !/NB only \(pipeline\)/ { gsub(/^ +| +$/, "", $2); gsub(/^ +| +$/, "", $3); gsub(/^ +| +$/, "", $4); printf "- [ ] %s (upstream %s, was: %s)\n", $2, $3, $4 }')
      printf '%s\n' "${out:-(no fixes listed)}"
    else
      echo "- [ ] \`$prev\` has no NB-PATCHES.md: list its NB commits and carry or drop each."
    fi
    return 0
  fi
  echo "First release line: the NB commits of the legacy branches (each against the upstream branch it was based on). Carry each by pull request, or mark it dropped if upstream has it."
  for entry in "${LEGACY_SOURCES[@]}"; do
    read -r branch base note <<< "$entry"
    echo ""
    echo "**\`$branch\`** ($note; against upstream \`$base\`):"
    echo ""
    # shellcheck disable=SC2016  # the backticks and \( ) are jq string syntax, not shell
    if out=$(gh api "repos/$UPSTREAM/compare/$base...${REPO%%/*}:${REPO#*/}:$branch" \
        --jq '.commits[] | select(.parents | length == 1) | "- [ ] `\(.sha[0:7])` \(.commit.message | split("\n")[0])"' 2>/dev/null); then
      if [ -z "$out" ]; then
        echo "- (no commits that upstream \`$base\` lacks: its content is already upstream)"
      else
        printf '%s\n' "$out"
      fi
    else
      echo "- [ ] couldn't compare \`$branch\` with upstream \`$base\`: list its NB commits by hand."
    fi
  done
}
