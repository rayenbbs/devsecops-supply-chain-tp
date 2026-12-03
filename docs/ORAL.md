# Fiche orale (à retenir)

## La phrase d'ouverture
« Avant, on détectait les vulnérabilités. Maintenant, on **prouve** cryptographiquement que ce qui tourne
en production est exactement ce que la CI a construit, scanné et signé. Tout le reste est refusé par l'API Kubernetes. »

## Les 2 failles de l'audit, et leur réponse
1. **Un dev déploie une image non vérifiée** : Cosign signe le digest en CI + Kyverno `verifyImages` en Enforce.
2. **Configs permissives + secrets en clair** : Gitleaks (hook + CI), SOPS/age, Trivy config, manifestes durcis, policy `pod-hardening`.

## Ordre du pipeline (et pourquoi cet ordre)
secret-scan → iac-scan → SAST/SCA → build + scan image → SBOM + signature → déploiement.
« Fail fast » : les contrôles rapides et bon marché d'abord. T2 échoue **avant** la construction de l'image.

## Définitions en une phrase
- **Supply chain** : tout ce qui transforme le code en artefact qui tourne (dépendances, build, registre, déploiement). Chaque maillon est une cible (SolarWinds, Codecov, xz-utils).
- **Gitleaks** : regex + entropie sur le diff indexé (hook) et sur tout l'historique (CI).
- **Pourquoi hook ET CI** : le hook est local et se contourne (`--no-verify`, pas installé). La CI est le vrai contrôle ; le hook évite juste que le secret sorte du poste.
- **SOPS** : chiffre les **valeurs** d'un YAML, pas les clés. Le fichier reste lisible et diffable. **age** : chiffrement asymétrique simple ; la clé publique chiffre (dans `.sops.yaml`), la privée déchiffre (CI et poste).
- **Révoquer > réécrire l'historique** : une fois poussé, le secret est compromis (clones, forks, caches, bots qui scannent GitHub en quelques secondes).
- **Trivy config / Checkov** : analyse statique de l'IaC contre des règles (KSV017 = privileged, KSV012 = runAsNonRoot, KSV014 = readOnlyRootFilesystem).
- **SBOM** : la liste des ingrédients de l'image (paquets, versions, licences). CycloneDX (OWASP) ou SPDX (Linux Foundation). Sert à répondre en minutes à « sommes-nous touchés par la CVE X ? ».
- **Syft** produit le SBOM ; **Grype/Trivy** cherchent les CVE.
- **Cosign** (projet Sigstore) : signe une image OCI. La signature est un objet stocké dans le registre (tag `sha256-<digest>.sig`). **Rekor** = journal de transparence public, infalsifiable, qui horodate la signature.
- **Digest vs tag** : le tag est une étiquette mobile ; le digest est le SHA-256 du manifeste, il change si un seul octet change. On signe et on déploie **le digest**.
- **Admission controller** : étape de l'API server **après** authentification/autorisation et **avant** l'écriture dans etcd. Mutating puis validating. Kyverno s'y branche par webhook.
- **Kyverno vs OPA Gatekeeper** : Kyverno écrit ses policies en YAML Kubernetes natif (pas de Rego) et sait vérifier des signatures (`verifyImages`).
- **Enforce vs Audit** : Enforce refuse la requête ; Audit l'accepte et écrit un PolicyReport.
- **NetworkPolicy** : pare-feu entre pods. Sans policy, tout parle à tout. On part de `default-deny`, puis on ouvre au cas par cas. Il faut un CNI qui l'applique (Calico, Cilium ; kindnet récent).
- **Pod Security Admission `restricted`** : contrôle intégré à Kubernetes, en plus de Kyverno (défense en profondeur).

## Les 5 valeurs de securityContext et le risque de chacune
| Réglage | Il empêche |
|---|---|
| `runAsNonRoot: true` | de tourner en root (UID 0) |
| `privileged: false` | l'accès complet aux devices et au noyau de l'hôte |
| `allowPrivilegeEscalation: false` | de regagner des droits par setuid (`no_new_privs`) |
| `readOnlyRootFilesystem: true` | de déposer un binaire ou modifier le code |
| `capabilities.drop: ["ALL"]` | les privilèges root fractionnés (NET_RAW, SYS_ADMIN...) |

## Les 4 tests, à raconter avec la capture
- **T1** : faux `AKIA...` → le hook affiche `leaks found: 1`, commit refusé. Avec `--no-verify` et push, le job `secret-scan` est rouge.
- **T2** : `privileged: true` → `iac-scan` rouge sur KSV017 (HIGH), `build-sign` et `deploy` sautés : aucune image construite.
- **T3** : image construite et poussée à la main → `admission webhook "mutate.kyverno.svc-fail" denied the request ... verify-image-signature ... no signatures found`.
- **T4** : push sur `main` → 5 jobs verts, artefact `sbom.cdx.json`, `cosign verify` OK, pod `Running` avec l'image `@sha256:`.

## Questions probables du prof
- *Et si quelqu'un vole la clé privée ?* Il peut signer. Parades : clé dans un KMS/HSM, rotation, ou **keyless** (certificat court lié à l'identité OIDC du workflow GitHub, vérifié par Kyverno sur `subject`/`issuer`).
- *Et si un admin supprime la policy Kyverno ?* RBAC strict, policies gérées en GitOps (Argo CD les remet), alertes d'audit. Kyverno protège la chaîne, pas un admin malveillant.
- *Pourquoi signer le digest et pas le tag ?* Le tag se déplace ; une signature sur un tag ne prouve rien sur le contenu.
- *Pourquoi `imageReferences: "*"` ?* Sinon un dev pousse sur un autre registre et passe à côté de la règle.
- *Différence SBOM / scan de vulnérabilités ?* Le SBOM est un inventaire stable ; le scan compare cet inventaire à une base de CVE qui change chaque jour.
- *Différence SAST / SCA / DAST / RASP ?* Code source / dépendances / application en marche vue de l'extérieur / protection dans le runtime de l'application.
- *Pourquoi le pod hardening dans Kyverno si Trivy le vérifie déjà en CI ?* La CI contrôle ce qui passe par la CI ; l'admission contrôle **tout**, même un `kubectl apply` manuel.
- *Que fait DefectDojo ?* Il importe les rapports JSON de tous les outils, déduplique, suit le statut (actif, faux positif, accepté) : la dette de sécurité au même endroit.
- *Limites de votre solution ?* Image de base épinglée par version et non par digest ; clé longue durée ; Kyverno indisponible = choix fail-closed à assumer ; SLSA provenance non générée.

## Vocabulaire bonus
SLSA (niveaux de garantie du build), in-toto (attestations), provenance, Zero-Trust, défense en profondeur, shift-left, fail-closed.
