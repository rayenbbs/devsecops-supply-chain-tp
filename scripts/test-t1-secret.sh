#!/usr/bin/env bash
# T1: a commit with a fake cloud key. Expected: the pre-commit hook refuses it.
# Part 2 (CI): commit with --no-verify on a branch and push: the secret-scan job fails.
set -uo pipefail
cd "$(git rev-parse --show-toplevel)"

# Built at runtime so that this script itself holds no key (else the hook would refuse this script too).
FAKE_ID="AKIA""TQTESTKEYQ7Z3M4X"
FAKE_SECRET="$(head -c 30 /dev/urandom | base64 | tr -d '/+=' | head -c 40)"
printf 'AWS_ACCESS_KEY_ID = "%s"\nAWS_SECRET_ACCESS_KEY = "%s"\n' "$FAKE_ID" "$FAKE_SECRET" > app/leak.py
git add app/leak.py

if git commit -m "test: T1 leaked key"; then
  echo "T1 FAIL: the commit was accepted"; git reset --soft HEAD~1
else
  echo "T1 OK: the pre-commit hook refused the commit"
fi
git restore --staged app/leak.py && rm -f app/leak.py
