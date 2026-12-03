#!/usr/bin/env bash
# T4 on the local cluster: deploy the digest that the CI built and signed.
# Usage: scripts/deploy-signed.sh ghcr.io/<owner>/devsecops-tp-app@sha256:<digest>
#   (the digest is in the log of the "Push and read the immutable digest" step)
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
REF="${1:?image reference with @sha256 digest}"
PLACEHOLDER="ghcr.io/REPLACE_OWNER/devsecops-tp-app@sha256:0000000000000000000000000000000000000000000000000000000000000000"

cosign verify --key cosign.pub "$REF" > /dev/null && echo "Cosign: signature OK"
# The SBOM attestation was not sent to the public log (too large), hence --insecure-ignore-tlog.
cosign verify-attestation --key cosign.pub --type cyclonedx --insecure-ignore-tlog=true "$REF" > /dev/null && echo "Cosign: SBOM attestation OK"

kubectl kustomize k8s | sed "s#${PLACEHOLDER}#${REF}#" | kubectl apply -f -
kubectl -n tp-app rollout status deploy/tp-app --timeout=180s
kubectl -n tp-app get pods -o wide
