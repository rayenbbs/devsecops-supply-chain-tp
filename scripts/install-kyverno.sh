#!/usr/bin/env bash
# Installs Kyverno in the current kubectl context and applies the two Enforce ClusterPolicies.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
KYVERNO_VERSION="${KYVERNO_VERSION:-v1.13.2}"

# create, not apply: the Kyverno CRDs are too large for the last-applied annotation.
kubectl create -f "https://github.com/kyverno/kyverno/releases/download/${KYVERNO_VERSION}/install.yaml" 2>/dev/null \
  || echo "Kyverno already installed"
kubectl -n kyverno rollout status deploy/kyverno-admission-controller --timeout=300s

kubectl apply -f kyverno/
kubectl wait --for=condition=Ready clusterpolicy --all --timeout=120s
kubectl get clusterpolicy
