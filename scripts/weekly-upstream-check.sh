#!/usr/bin/env bash
# Weekly upstream check (AWS-196): reports new fixed upstream ACA-Py releases (X.Y.Z) and security fixes to
# the EAPI team as issues in this fork. Report only: it changes no branch. The fork's main is frozen (nb-devops
# ruleset freeze-main) and not used by the pipeline, so it isn't compared with upstream.
set -euo pipefail
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/lib.sh"

if [ "${DRY_RUN:-0}" != "1" ] && ! issues_enabled; then
  echo "::error::Issues are turned off in $REPO, so this check can't report. Turn them on (docs/WORKFLOWS.md)."
  exit 1
fi

TMP=$(mktemp -d)
summary "## Weekly upstream check ($(date -u +%Y-%m-%d))"
summary ""

# Our lines: nb/<upstream release>
gh api "repos/$REPO/branches" --paginate --jq '.[].name | select(startswith("nb/")) | ltrimstr("nb/")' > "$TMP/lines"

# Upstream's fixed releases (no drafts, pre-releases or moving -lts tags), newest first
fixed_releases > "$TMP/releases"

# Newest release we have a line for; report releases published after it (or the last 90 days if none)
SINCE=""
while IFS=$'\t' read -r tag published _url; do
  if grep -qxF "$tag" "$TMP/lines"; then SINCE="$published"; break; fi
done < "$TMP/releases"
if [ -z "$SINCE" ]; then
  SINCE=$(date -u -d '90 days ago' +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -v-90d +%Y-%m-%dT%H:%M:%SZ)
  summary "No nb/* line matches an upstream release; reporting releases since $SINCE."
else
  summary "Newest release with a line: published $SINCE."
fi

# Published upstream security advisories (public)
gh api "repos/$UPSTREAM/security-advisories?state=published&per_page=100" \
  --jq '.[] | [.ghsa_id, (.cve_id // "-"), .severity, .published_at, .summary] | @tsv' > "$TMP/advisories" 2>/dev/null || : > "$TMP/advisories"

new=0
while IFS=$'\t' read -r tag published url; do
  [[ "$published" > "$SINCE" ]] || continue
  grep -qxF "$tag" "$TMP/lines" && continue
  new=$((new + 1))
  notes=$(gh api "repos/$UPSTREAM/releases/tags/$tag" --jq .body)
  prs=$(printf '%s' "$notes" | { grep -oE "github.com/[^/ ]+/acapy/pull/[0-9]+" || true; } | sort -u | wc -l | tr -d ' ')
  sec=$(printf '%s' "$notes" | { grep -ioE "GHSA-[a-z0-9-]+|CVE-[0-9]+-[0-9]+|security" || true; } | sort -uf | tr '\n' ' ')
  {
    echo "Upstream \`$UPSTREAM\` released **$tag** on ${published%%T*}. We have no \`nb/$tag\` line yet."
    echo ""
    echo "- Release notes: $url ($prs upstream pull requests linked)"
    echo "- Security mentions in the notes: ${sec:-none}"
    echo "- Upstream advisories published since ${SINCE%%T*}:"
    awk -F'\t' -v s="$SINCE" '$4 > s { printf "  - %s (%s, %s): %s\n", $1, $2, $3, $5 }' "$TMP/advisories"
    echo ""
    echo "To start a line: run the **Start release line** workflow (nb-tools) with this tag; see docs/RELEASE-LINES.md."
  } > "$TMP/body"
  create_issue_once "Upstream ACA-Py $tag released" "$TMP/body"
  summary "- New: [$tag]($url) (${published%%T*}), security mentions: ${sec:-none}"
done < "$TMP/releases"
if [ "$new" -eq 0 ]; then summary "- No new upstream releases."; fi

