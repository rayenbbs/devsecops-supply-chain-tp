#!/usr/bin/env bash
# T3: build an image by hand, push it, kubectl apply. Expected: Kyverno refuses it (no Cosign signature).
# Needs a local Kind cluster with Kyverno and the policies of kyverno/.
set -uo pipefail
cd "$(git rev-parse --show-toplevel)"
PLACEHOLDER="ghcr.io/REPLACE_OWNER/devsecops-tp-app@sha256:0000000000000000000000000000000000000000000000000000000000000000"

# ttl.sh: anonymous public registry, the image expires after 1 h. Any registry gives the same result.
IMAGE="ttl.sh/tp-app-manual-$(date +%s):1h"
docker build -t "$IMAGE" app && docker push "$IMAGE"

if kubectl kustomize k8s | sed "s#${PLACEHOLDER}#${IMAGE}#" | kubectl apply -f -; then
  echo "T3 FAIL: the unsigned image was deployed"
else
  echo "T3 OK: the Kubernetes API refused the unsigned image"
fi
