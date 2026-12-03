#!/usr/bin/env bash
# T2: set privileged: true in the manifest and push on a branch.
# Expected: the iac-scan job fails, and build-sign never starts.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"

git switch -c test/t2-privileged
sed -i 's/privileged: false/privileged: true/' k8s/deployment.yaml
git commit -am "test: T2 privileged container"
git push -u origin test/t2-privileged
echo "Open the Actions tab: iac-scan is red (KSV017 privileged), the later jobs are skipped."
echo "Clean up after the screenshot: git switch main && git branch -D test/t2-privileged && git push origin --delete test/t2-privileged"
