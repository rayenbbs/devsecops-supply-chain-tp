# Synthèse technique

## 1. Secrets

| Problème | Correction |
|---|---|
| Clé d'accès cloud en clair dans `app/config.py` et dans l'historique Git | Clé révoquée chez le fournisseur ; fichier supprimé ; historique réécrit (`scripts/purge-secret-history.sh`, `git filter-branch` + `gc`) |
| Rien n'empêche un nouveau commit de secret | Hook `pre-commit` Gitleaks (`.githooks/pre-commit`) |
| Le hook se contourne avec `--no-verify` | Job CI `secret-scan` bloquant, en premier, sur **tout** l'historique (`fetch-depth: 0`) |
| Secret applicatif nécessaire au runtime | Nouvelle valeur chiffrée par SOPS + age dans `secrets/app-secrets.enc.yaml` (seules les valeurs `stringData` sont chiffrées) ; déchiffrée au déploiement avec la clé age stockée dans le secret CI `SOPS_AGE_KEY` ; injectée par `secretKeyRef` |

Une réécriture d'historique ne suffit pas : toute copie (fork, clone, cache) garde la clé. La révocation est la vraie correction.

## 2. Manifestes Kubernetes (IaC)

| Avant | Risque | Après |
|---|---|---|
| `privileged: true` | Accès total au noyau de l'hôte, évasion du conteneur | `privileged: false` |
| `runAsUser: 0`, pas de `USER` dans le Dockerfile | Root dans le conteneur, root sur l'hôte en cas d'évasion | `USER 10001` + `runAsNonRoot: true`, `runAsUser: 10001` |
| Pas de `allowPrivilegeEscalation` | Un binaire setuid regagne les privilèges | `allowPrivilegeEscalation: false` |
| Système de fichiers en écriture | Un attaquant dépose un outil ou modifie le code | `readOnlyRootFilesystem: true` + `emptyDir` sur `/tmp` seulement |
| Capabilities Linux par défaut | `NET_RAW`, `CHOWN`... utiles à un attaquant | `capabilities.drop: ["ALL"]` |
| Pas de limites | Déni de service sur le nœud | `requests` et `limits` CPU/mémoire |
| Tag `:latest` | Image mutable : on ne sait pas ce qui tourne, la signature ne garantit rien | Image référencée par digest `@sha256:` |
| Pas de NetworkPolicy | Tout pod du cluster joint l'API, l'API joint Internet | `default-deny-all` + entrée 8080 depuis le namespace + sortie DNS seule |
| Jeton de service monté | Accès à l'API Kubernetes après compromission | `automountServiceAccountToken: false` |
| — | — | `seccompProfile: RuntimeDefault`, namespace en Pod Security `restricted` |

Contrôle : `trivy config` en CI, échec sur HIGH/CRITICAL, avant toute construction d'image.

## 3. Pourquoi la CI ne peut pas être contournée

1. Le pipeline signe l'image **par son digest** (hash SHA-256 du contenu) avec la clé privée Cosign.
   Cette clé n'existe que dans les secrets chiffrés de GitHub Actions. Aucun développeur ne l'a.
2. La signature est stockée dans le registre à côté de l'image et inscrite dans le journal public Rekor.
3. Kyverno est un webhook d'admission : **chaque** création de pod passe par lui, qu'elle vienne de la CI, de `kubectl` ou d'un contrôleur.
4. La policy `verify-image-signature` (Enforce, `imageReferences: "*"`) vérifie la signature avec la clé publique de la CI. Sans signature valide, l'API répond par un refus et rien n'est créé.
5. Signer le digest et non le tag : si quelqu'un repousse un autre contenu sous le même tag, le digest change et la signature ne correspond plus. `mutateDigest` fige le pod sur le digest vérifié.
6. Une image construite à la main (T3) n'a pas de signature. Une image modifiée après signature a un autre digest. Une image signée avec une autre clé échoue à la vérification. Les trois cas sont refusés.
7. La policy `pod-hardening` rejoue les règles de l'étape 2 à l'admission : même un manifeste qui échappe à la CI ne peut pas lancer de pod root, privilégié ou en `:latest`.

Limites : un administrateur du cluster peut supprimer la policy (à protéger par RBAC et GitOps) ; la clé privée est un point unique (alternative : signature keyless OIDC de Sigstore) ; les images de base ne sont pas épinglées par digest.

## 4. SBOM

Syft génère un SBOM CycloneDX de l'image construite. Il est gardé comme artefact de build et attaché à l'image par une attestation signée (`cosign attest`). On sait donc quels paquets sont dans l'image qui tourne, et on peut chercher une nouvelle CVE dans tous les SBOM sans reconstruire.
