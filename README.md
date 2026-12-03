# TP DevSecOps : Supply Chain logicielle et Policy-as-Code

Chaîne Zero-Trust : aucune image ne tourne dans le namespace `tp-app` si elle n'a pas été
produite, analysée et signée par le pipeline CI.

```
git commit ──► [pre-commit Gitleaks] ──► push ──► GitHub Actions
                                                    1. secret-scan   Gitleaks, tout l'historique
                                                    2. iac-scan      Trivy config (HIGH/CRITICAL = échec)
                                                    3. sast-sca      Bandit + Trivy fs
                                                    4. build-sign    build, Trivy image, push par digest,
                                                                     SBOM Syft (CycloneDX), cosign sign + attest
                                                    5. deploy        Kind + Kyverno (Enforce) + SOPS + kubectl apply
kubectl apply (à la main) ──► API Kubernetes ──► webhook Kyverno ──► refus si signature absente/invalide
```

## Arborescence

| Chemin | Rôle |
|---|---|
| `app/` | API Flask + front statique, `Dockerfile` non-root |
| `k8s/` | Manifestes durcis : Deployment, Service, NetworkPolicy, Namespace (PSA `restricted`) |
| `secrets/app-secrets.enc.yaml` | Secret Kubernetes chiffré par SOPS (clé age) |
| `.githooks/pre-commit` | Hook Gitleaks |
| `.github/workflows/supply-chain.yml` | Pipeline CI/CD |
| `kyverno/` | 2 ClusterPolicy en `Enforce` : signature Cosign, durcissement des pods |
| `scripts/` | Installation, purge de l'historique, tests T1 à T4, import DefectDojo |
| `docs/SYNTHESE.md` | Synthèse technique (livrable) |

## Mise en place (une fois)

Outils : `git`, `docker`, `gh`, `gitleaks`, `sops`, `age`, `cosign`, `kind`, `kubectl` (Git Bash sous Windows).

1. Créer le dépôt GitHub et pousser : `gh repo create devsecops-tp --public --source . --push`
2. `bash scripts/setup.sh` : hook, clé age + `.sops.yaml` + secret chiffré, paire de clés Cosign,
   clé publique dans la policy Kyverno, secrets GitHub `COSIGN_PRIVATE_KEY`, `COSIGN_PASSWORD`, `SOPS_AGE_KEY`.
3. `git add -A && git commit -m "feat: SOPS secret and Cosign public key" && git push`
4. Après le premier push d'image : GitHub, Packages, `devsecops-tp-app`, Package settings,
   visibilité **Public** (Kind et Kyverno lisent l'image et la signature sans identifiants).

## Scénarios de validation

| Test | Commande | Résultat attendu |
|---|---|---|
| T1 | `bash scripts/test-t1-secret.sh` puis le même commit avec `--no-verify` poussé sur une branche | Commit refusé par le hook ; job `secret-scan` rouge |
| T2 | `bash scripts/test-t2-privileged.sh` | Job `iac-scan` rouge (KSV017), `build-sign` jamais lancé |
| T3 | `bash scripts/kind-up.sh` puis `bash scripts/test-t3-unsigned.sh` | `admission webhook ... denied ... verify-image-signature` |
| T4 | push sur `main` (job `deploy` vert) puis `bash scripts/deploy-signed.sh <image@sha256>` en local | Pod `Running`, SBOM en artefact et en attestation |

Captures à garder dans `docs/preuves/` : sortie du hook (T1), job `iac-scan` rouge (T2),
refus Kyverno dans le terminal (T3), pipeline vert + `kubectl get pods` + artefact SBOM (T4).

## Bonus DefectDojo

```
DD_URL=http://localhost:8080 DD_TOKEN=<clé API v2> bash scripts/defectdojo-import.sh <run id>
```
