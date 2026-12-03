#!/usr/bin/env bash
# One-time setup, run from the repository root in Git Bash (or Linux/macOS).
# Needs: git, age, sops, cosign, gh (logged in on the GitHub repository of this TP).
#   1. activate the Gitleaks pre-commit hook
#   2. create the age key and encrypt the new (rotated) application secret with SOPS
#   3. create the Cosign key pair, write the public key into the Kyverno policy
#   4. store the private keys in the GitHub Actions secrets
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"

echo "== 1. Gitleaks pre-commit hook"
git config core.hooksPath .githooks
chmod +x .githooks/pre-commit

echo "== 2. SOPS + age"
AGE_KEY_FILE="${SOPS_AGE_KEY_FILE:-$HOME/.config/sops/age/keys.txt}"
if [ ! -f "$AGE_KEY_FILE" ]; then
  mkdir -p "$(dirname "$AGE_KEY_FILE")"
  age-keygen -o "$AGE_KEY_FILE"
fi
AGE_PUBLIC_KEY="$(age-keygen -y "$AGE_KEY_FILE")"
cat > .sops.yaml <<EOF
creation_rules:
  - path_regex: secrets/.*\.yaml$
    encrypted_regex: ^(data|stringData)$
    age: ${AGE_PUBLIC_KEY}
EOF

# The leaked key is revoked at the provider. This is the NEW key, typed by you, never written in clear in Git.
read -rsp "New STORAGE_API_KEY (the rotated value): " NEW_KEY; echo
PLAIN=secrets/app-secrets.plain.yaml
cat > "$PLAIN" <<EOF
apiVersion: v1
kind: Secret
metadata:
  name: tp-app-secrets
  namespace: tp-app
type: Opaque
stringData:
  STORAGE_API_KEY: "${NEW_KEY}"
EOF
SOPS_AGE_KEY_FILE="$AGE_KEY_FILE" sops --encrypt "$PLAIN" > secrets/app-secrets.enc.yaml
rm -f "$PLAIN"
echo "Encrypted: secrets/app-secrets.enc.yaml"

echo "== 3. Cosign key pair"
if [ ! -f cosign.pub ]; then
  read -rsp "Password for the Cosign private key: " COSIGN_PASSWORD; echo
  export COSIGN_PASSWORD
  cosign generate-key-pair
else
  read -rsp "Password of the existing cosign.key: " COSIGN_PASSWORD; echo
fi
python - <<'PY'
import re, pathlib
key = pathlib.Path("cosign.pub").read_text().strip()
indented = "\n".join("                      " + line for line in key.splitlines())
p = pathlib.Path("kyverno/verify-image-signature.yaml")
text = p.read_text()
text = re.sub(r"(publicKeys: \|-\n)(?: {22}.*\n)+", lambda m: m.group(1) + indented + "\n", text)
p.write_text(text)
PY
echo "Public key written into kyverno/verify-image-signature.yaml"

echo "== 4. GitHub Actions secrets"
gh secret set COSIGN_PRIVATE_KEY < cosign.key
gh secret set COSIGN_PASSWORD --body "$COSIGN_PASSWORD"
gh secret set SOPS_AGE_KEY < "$AGE_KEY_FILE"
echo "Done. Delete cosign.key from this machine once you have a backup: the CI holds it now."
