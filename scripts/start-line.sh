#!/usr/bin/env bash
# Open the first pull request of a new release line (AWS-196). Run by a person, from an nb-tools checkout,
# after an admin has created the line at its upstream commit:
#   scripts/start-line.sh nb/<tag>
# It copies templates/line/ onto a branch nb-setup/<tag> made from the line, fills .nb/line.env and
# NB-PATCHES.md, pushes that branch and opens the pull request into nb/<tag>. A person does this, not a
# workflow: GITHUB_TOKEN may not add files under .github/workflows. Needs git, gh (your own login), jq.
set -euo pipefail
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/lib.sh"

LINE="${1:?usage: scripts/start-line.sh nb/<tag>}"
[[ "$LINE" =~ ^nb/[0-9A-Za-z][0-9A-Za-z._-]*$ ]] || { echo "Not a line name: $LINE" >&2; exit 1; }
TAG="${LINE#nb/}"; TAG="${TAG%-exception-*}"
TOOLS="$(cd "$(dirname "$0")/.." && pwd)"
SETUP="nb-setup/${LINE#nb/}"

LINE_HEAD=$(gh api "repos/$REPO/branches/$LINE" --jq .commit.sha) || { echo "$LINE doesn't exist yet: an admin creates it first." >&2; exit 1; }
if gh api "repos/$UPSTREAM/git/ref/tags/$TAG" > /dev/null 2>&1; then
  COMMIT=$(resolve_commit "$UPSTREAM" "$TAG")
else
  COMMIT="$LINE_HEAD"   # exception line from a non-release ref: the line starts where the admin created it
fi
[ "$LINE_HEAD" = "$COMMIT" ] || { echo "$LINE is at $LINE_HEAD, not at the upstream commit $COMMIT: it already has commits. Stop." >&2; exit 1; }

PYTHON_VERSION=$(gh api "repos/$UPSTREAM/contents/.github/workflows/publish.yml?ref=$COMMIT" -H "Accept: application/vnd.github.raw" |
  grep -m1 -oE 'python-version: *\[ *"[0-9.]+"' | grep -oE '[0-9]+\.[0-9]+') || true
[ -n "${PYTHON_VERSION:-}" ] || { echo "Couldn't read python-version from upstream's publish.yml at $COMMIT. Stop." >&2; exit 1; }

PREV=$(gh api "repos/$REPO/branches" --paginate --jq '.[].name | select(startswith("nb/"))' | grep -vxF "$LINE" | sort -V | tail -1 || true)
CHECKLIST="(no previous line)"
if [ -n "$PREV" ]; then
  if PATCHES=$(gh api "repos/$REPO/contents/NB-PATCHES.md?ref=$PREV" -H "Accept: application/vnd.github.raw" 2>/dev/null); then
    CHECKLIST=$(printf '%s\n' "$PATCHES" | awk -F'|' '/^\|/ && !/^\|[- ]*\|/ && !/Our PR/ && !/NB only \(pipeline\)/ { gsub(/^ +| +$/, "", $2); gsub(/^ +| +$/, "", $3); gsub(/^ +| +$/, "", $4); printf "- [ ] %s (upstream %s, was: %s)\n", $2, $3, $4 }')
    [ -z "$CHECKLIST" ] && CHECKLIST="(no fixes listed on $PREV)"
  else
    CHECKLIST="- [ ] $PREV has no NB-PATCHES.md: list its NB commits and carry or drop each."
  fi
fi

WORK=$(mktemp -d)
git clone --quiet --branch "$LINE" "https://github.com/$REPO.git" "$WORK/line"
cd "$WORK/line"
git switch --quiet -c "$SETUP"
cp -R "$TOOLS/templates/line/." .

sed -i.bak \
  -e "s|@@UPSTREAM_REPOSITORY@@|$UPSTREAM|g" -e "s|@@UPSTREAM_TAG@@|$TAG|g" \
  -e "s|@@UPSTREAM_COMMIT@@|$COMMIT|g" -e "s|@@PYTHON_VERSION@@|$PYTHON_VERSION|g" .nb/line.env
EXC=""; [ "$LINE" != "nb/$TAG" ] && EXC=" · **Exception line**: see the Start release line issue for owner, reason and end date"
CHK_FILE="$WORK/checklist"; printf '%s\n' "$CHECKLIST" > "$CHK_FILE"
awk -v line="$LINE" -v up="$UPSTREAM" -v tag="$TAG" -v commit="$COMMIT" -v date="$(date -u +%Y-%m-%d)" \
    -v prev="${PREV:-none}" -v exc="$EXC" -v bbs="pending (Vivek)" -v chk="$CHK_FILE" '
  /@@CHECKLIST@@/ { while ((getline l < chk) > 0) print l; next }
  { gsub(/@@LINE@@/, line); gsub(/@@UPSTREAM_REPOSITORY@@/, up); gsub(/@@UPSTREAM_TAG@@/, tag)
    gsub(/@@UPSTREAM_COMMIT@@/, commit); gsub(/@@DATE@@/, date); gsub(/@@PREVIOUS_LINE@@/, prev)
    gsub(/@@EXCEPTION@@/, exc); gsub(/@@BBS_CONFIRMATION@@/, bbs); print }' NB-PATCHES.md > NB-PATCHES.md.new
mv NB-PATCHES.md.new NB-PATCHES.md
rm -f .nb/line.env.bak
if grep -rq '@@' .nb/line.env NB-PATCHES.md; then echo "A placeholder was left unfilled. Stop." >&2; exit 1; fi

git add .github/actions/nb-build .github/workflows/nb-build-push.yml .github/workflows/nb-pr-check.yml \
  NB-PATCHES.md .trivyignore.yaml .nb/line.env
git commit --quiet -m "$LINE: build pipeline and NB-PATCHES.md (AWS-196)"
git push --quiet -u origin "$SETUP"
gh pr create -R "$REPO" --base "$LINE" --head "$SETUP" \
  --title "$LINE: build pipeline and NB-PATCHES.md (AWS-196)" \
  --body "First pull request of \`$LINE\` (from \`$UPSTREAM\` \`$TAG\`, commit \`$COMMIT\`): adds the build and push workflow, the pull-request build check, NB-PATCHES.md, .trivyignore.yaml and .nb/line.env from nb-tools templates/line. Needs 1 approval and passing \`tests\` and \`PostgreSQL Integration Tests\`. After it merges, the first image is built and pushed to ECR eapi/acapy."
echo "Opened. Working copy: $WORK/line"
