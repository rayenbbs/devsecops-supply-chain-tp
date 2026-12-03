#!/usr/bin/env bash
# Local cluster for T3/T4: Kind + Kyverno + the two policies + the SOPS secret.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"

kind get clusters | grep -qx tp-devsecops || kind create cluster --name tp-devsecops
kubectl config use-context kind-tp-devsecops
bash scripts/install-kyverno.sh
kubectl apply -f k8s/namespace.yaml
sops --decrypt secrets/app-secrets.enc.yaml | kubectl apply -f -
