#!/usr/bin/env bash
# Removes the leaked credentials from EVERY commit (the key is revoked first: a rewrite alone does not undo a leak).
# After this, push with --force and ask every clone to re-clone.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"

git filter-branch --force --index-filter \
  'git rm --cached --ignore-unmatch app/config.py' \
  --prune-empty -- --all

# Drop the old objects so that they cannot come back from the reflog.
rm -rf .git/refs/original
git reflog expire --expire=now --all
git gc --prune=now --aggressive --quiet

if git log --all -p | grep -E "AKIA[A-Z2-7]{16}" >/dev/null; then
  echo "FAIL: a key is still in the history"; exit 1
fi
echo "OK: no AWS key in the history"
