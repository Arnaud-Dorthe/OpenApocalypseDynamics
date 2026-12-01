#!/usr/bin/env bash
# Synchronise this fork with its upstream without replacing README.md.
#
# Git applies a merge driver only when both sides changed the file.
# When only upstream edits README.md, a plain merge takes that
# version. This script always puts the pre-merge README.md back
# before the merge commit.
#
# Usage: ./sync-upstream.sh [remote] [branch]
# Default: ./sync-upstream.sh upstream master
set -euo pipefail

remote="${1:-upstream}"
branch="${2:-master}"

cd "$(git rev-parse --show-toplevel)"

if ! git diff --quiet || ! git diff --cached --quiet; then
  echo "Des modifications suivies sont en cours. Validez-les ou rangez-les avant la synchronisation." >&2
  exit 1
fi

saved="$(mktemp)"
cleanup() { rm -f "$saved"; }
trap cleanup EXIT
cp -a -- README.md "$saved"

git fetch "$remote" "$branch"

set +e
# FETCH_HEAD is the commit just fetched. "$remote/$branch" is wrong
# when the remote path is "." (it becomes "./branch").
git -c merge.ours.driver=true merge --no-commit --no-ff FETCH_HEAD
status=$?
set -e

merge_head="$(git rev-parse --git-path MERGE_HEAD)"

if [[ "$status" -ne 0 ]]; then
  cp -a -- "$saved" README.md
  git add -- README.md
  if [[ ! -f "$merge_head" ]]; then
    exit "$status"
  fi
  if git ls-files -u | grep -q .; then
    echo "La fusion a d'autres conflits. README.md a été conservé." >&2
    exit 1
  fi
fi

if [[ ! -f "$merge_head" ]]; then
  echo "Déjà à jour. README.md inchangé."
  exit 0
fi

cp -a -- "$saved" README.md
git add -- README.md

marker='README.md merge=ours'
if ! grep -qxF "$marker" .gitattributes 2>/dev/null; then
  printf '\n# Fork: never take upstream README.md.\n%s\n' "$marker" >> .gitattributes
  git add -- .gitattributes
fi

if git diff --cached --quiet; then
  git merge --abort
  echo "Déjà à jour. README.md inchangé."
  exit 0
fi

git commit -m "$(cat <<EOF
merge: sync with ${remote}/${branch}

Keep this fork's README.md.
EOF
)"

echo "Synchronisation terminée. README.md est resté celui de cette branche."
