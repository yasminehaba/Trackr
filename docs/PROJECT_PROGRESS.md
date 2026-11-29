# Trackr DevOps — Suivi du projet

> Dernière mise à jour : 2026-11-29 · Branche d'intégration : `develop` (travail sur branches `devops/*`, `security/*`, `docs/*` + Pull Request)

## Vue d'ensemble

| Phase | Intitulé | État |
|---|---|---|
| A | Fork et configuration du dépôt | ✅ Terminé |
| B | Audit de l'application | ✅ Terminé |
| C | Organisation du dépôt DevOps | ✅ Terminé |
| D | Intégration continue (GitHub Actions) | ✅ Terminé |
| E | Conteneurisation Docker | ✅ Terminé |
| F | Registre de conteneurs (GHCR) | ✅ Terminé |
| G | Déploiement continu (local, modèle pull) | ✅ Terminé |
| H | Préparation de Minikube | ✅ Terminé |
| I | Manifests Kubernetes (Kustomize) | ✅ Terminé |
| J | Déploiement sur Minikube | ✅ Terminé |
| K | Kubernetes avancé (Flyway, HPA, résilience, RBAC) | ✅ Terminé |
| L | Helm | ✅ Terminé |
| M | DevSecOps | ✅ Terminé (options reportées : actionlint, `open-in-view`) |
| N | Terraform (infrastructure AWS en code, rien de créé) | ✅ Validé en local · CI à confirmer |
| O | Ansible | 🔄 Code et CI finalisés · exécution réelle à valider (Vault) |
| P | Monitoring et observabilité | 🔄 Collecte validée · clôture Git et CI à confirmer |
| Q | Dashboards Grafana et alertes | 🔄 Validation finale à confirmer |
| T – Z | AWS (dernière étape) | ⏳ À faire |

## Phase A — Fork et configuration du dépôt ✅

- Fork : `yasminehaba/Trackr` · `upstream` = `juandavidperez/Trackr`
- Clone dans le système de fichiers WSL (`~/devopsProject/Trackr`), pas sous `/mnt/c`
- Authentification GitHub par clé SSH (ed25519)
- Branches : `main` (stable), `develop` (intégration, branche par défaut), branches de travail + PR
- `core.autocrlf=input` configuré

## Phase B — Audit de l'application ✅

### Résultats de validation (2026-11-19)

| Vérification | Résultat |
|---|---|
| Stack dev Docker Compose (db, backend, frontend) | ✅ 3 conteneurs démarrés, db *healthy* |
| `GET /api/health` (dev et prod) | ✅ `{"status":"UP"}` |
| Connexion `admin@trackr.dev` + Kanban (dev) | ✅ Fonctionnel |
| Tests backend (JUnit 5 + Mockito) | ✅ 126/126 — BUILD SUCCESS |
| Tests frontend (Vitest) | ✅ 101/101 — 18 fichiers |
| Image backend de production | ✅ Démarre et répond |
| Image frontend de production | ❌ Sert la page « Welcome to nginx! » (corrigé en phase E) |

## Phase C — Organisation du dépôt ✅

- `.gitattributes` : LF imposé (CRLF pour `*.cmd`/`*.bat`), binaires marqués — vérifié avec `git ls-files --eol`
- Documents de suivi : `PROJECT_PROGRESS.md`, `ARCHITECTURE.md`, `DECISIONS.md`
- README : nombres de tests corrigés (126 backend, 101 frontend)
- Commit `754ae1e`

## Phase D — Intégration continue ✅

- `ci.yml` réécrit : jobs `backend`, `frontend`, `security`, `helm` (ajouté en L), `terraform` (N), `ansible` (O, validation CI en attente), `ci-status`
- Déclencheurs : push sur `main`/`develop`, PR vers `main`/`develop`, lancement manuel
- Rapports JUnit publiés en artefacts + résumé dans l'onglet *Summary* (`scripts/ci/junit-summary.py`)
- Actions épinglées par SHA, `permissions: contents: read`

### Résultats de validation (2026-11-19)

| Exécution | Événement | Résultat |
|---|---|---|
| CI #1 | PR #1 ouverte | ✅ 4/4 jobs (backend 58 s, frontend 48 s) |
| CI #2 | Test volontairement cassé (`JwtTokenProviderTest`) | ❌ backend + CI status — échec détecté |
| CI #3 | Revert du test cassé | ✅ |
| CI #4 | Fusion de la PR #1 dans `develop` | ✅ |

## Phase E — Conteneurisation Docker ✅

- Frontend : nginx non-root (`nginx-unprivileged`, port 8080), page par défaut supprimée, `index.csr.html` renommé, proxy `/api` vers le backend (`BACKEND_URL`), `/healthz`, en-têtes de sécurité
- Backend : runtime JRE seul (Temurin 17), UID fixe 10001, `HEALTHCHECK` sur `/actuator/health`, heap adapté au conteneur
- Compose : PostgreSQL 16 partout ; en prod, seul le frontend est publié (port 80)
- Config nginx testée avec le build Angular réel : `/`, `/login`, `/projects/3` → page Trackr ; `/api/*` → backend ; `X-Forwarded-For` usurpé remplacé

### Résultats de validation (2026-11-19, `docker-compose.prod.yml`)

| Test | Résultat |
|---|---|
| Taille des images | backend 370 Mo (568 Mo avant, −35 %) · frontend 82,6 Mo (94,7 Mo avant) |
| Utilisateurs | `uid=10001(trackr)` · `uid=101(nginx)` — aucun conteneur root |
| Page servie | `<title>Trackr</title>` — bug « Welcome to nginx! » corrigé |
| Route SPA `/projects/1` | 200 |
| `/healthz` · `/api/health` via nginx | `ok` · `{"status":"UP"}` |
| Backend non exposé (port 8080) | Connexion refusée ✅ |
| Inscription + connexion via `/api` | JWT reçu (même origine, sans CORS) |
| Création de projet authentifiée | `id 1` créé |
| Persistance après `down` / `up` | Projet retrouvé (volume `trackr_pgdata` conservé) |
| Démarrage ordonné | db healthy → backend healthy (≈ 22 s) → frontend |

## Phase F — Registre de conteneurs (GHCR) ✅

- Workflow `publish.yml` : après une CI verte sur `main`/`develop`, sur tag `vX.Y.Z` ou manuellement
- Build → test de fumée (backend avec PostgreSQL, frontend : page Trackr + route SPA, utilisateur non-root) → scan Trivy (ajouté en M) → push
- Tags : `sha-<7>` (immuable), `develop`/`main`, `latest` (main), `X.Y.Z`/`X.Y` (release)
- `docker-compose.prod.yml` accepte `BACKEND_IMAGE` / `FRONTEND_IMAGE` pour lancer les images publiées
- Branche par défaut du fork passée à `develop` (condition pour `workflow_run`, ADR-012)

### Résultats de validation (2026-11-19)

| Test | Résultat |
|---|---|
| Publish (run 44535323193) | ✅ backend 3 min 55 s (test de fumée avec PostgreSQL) · frontend 1 min 44 s |
| Packages GHCR | `trackr-backend`, `trackr-frontend` — publics |
| `docker pull` sans identifiants | ✅ `sha-9482132` (backend `sha256:12c4b431…`, frontend `sha256:c5dd7a4f…`) |
| Stack lancée avec les images publiées (`--no-build`) | 3 conteneurs *healthy*, `<title>Trackr</title>`, API `UP` |
| Traçabilité | label `org.opencontainers.image.revision` = commit `948213298afd…` de `develop` |

## Phase G — Déploiement continu ✅

- Stratégie : *Continuous Delivery* — la CI produit automatiquement des images testées ; le déploiement local est tiré par la machine (`scripts/deploy.sh`), rien n'est exposé (ADR-013)
- `scripts/deploy.sh` : vérifie la publication sur GHCR, déploie, attend les healthchecks, contrôle page + API + image en cours, revient automatiquement à la version précédente en cas d'échec ; options `latest`, `<sha>`, `--rollback`, `--status` ; historique dans `.deploy/` (ignoré par Git)
- Script testé sur 10 scénarios simulés (succès, version non publiée, API cassée, conteneur unhealthy, retours arrière automatique et manuel, argument invalide)
- Validé sur la machine locale : déploiements réels successifs, échec simulé (`DEPLOY_SIMULATE_FAILURE=1`) avec retour arrière automatique, `--status`
- Sur Kubernetes, le même modèle « pull » est appliqué avec `helm upgrade --install --atomic` (phase L)

## Phase H — Préparation de Minikube ✅

- Cluster Minikube existant réutilisé (il héberge aussi le namespace `voting-app`)
- Addons `ingress` (ingress-nginx) et `metrics-server` activés
- Accès local uniquement : port-forward du contrôleur Ingress sur le port 8088, aucune exposition publique

## Phase I — Manifests Kubernetes ✅

- Kustomize : `k8s/base` + `k8s/overlays/local` (images GHCR, secrets générés depuis des fichiers ignorés par Git, host `trackr.local`)
- PostgreSQL en StatefulSet + PVC 2 Gi ; backend (2 à 4 répliques via le HPA, K2) ; frontend 2 répliques ; Ingress `/api` et `/`
- Pods durcis : non-root, système de fichiers en lecture seule, capabilities retirées, seccomp, requests/limits
- Sondes backend startup/liveness/readiness (readiness inclut la base) — CI 126/126 ✅ (PR #5)
- `kubectl kustomize` : 13 ressources · dry-run serveur sans erreur

## Phase J — Déploiement sur Minikube ✅

Version déployée : `sha-48c6c54` (2026-11-20) · Accès : `http://trackr.local:8088` (port-forward du contrôleur ingress-nginx)

| Étape | Résultat |
|---|---|
| Namespace, ConfigMap, Secrets | Créés ; secrets avec suffixe de hash |
| PostgreSQL | `postgres-0` 1/1, PVC `data-postgres-0` Bound 2 Gi |
| Backend | 1/1 Ready — readiness `UP` = connexion PostgreSQL validée |
| Frontend | 2/2 Ready |
| Services | `postgres` headless ; backend et frontend en ClusterIP (aucune IP externe) |
| Ingress | `/api` → backend, `/` → 2 pods frontend ; 404 sans le bon host |
| Cohérence | `kubectl diff -k` : aucune différence (exit 0) |
| Tests API | Connexion, projet, tâche, statut Kanban, dashboard |
| Tests navigateur | Inscription, connexion, projet, tâche, glisser-déposer persistant, dashboard |

Incident résolu : connexion refusée dans le navigateur (403) alors que `curl` réussissait. Cause : CORS — l'origine `http://trackr.local:8088` n'était pas autorisée (Spring Boot sur Kubernetes calcule son origine avec `X-Forwarded-Port: 80`). Correction : origine ajoutée dans l'overlay, puis `kubectl rollout restart` (variables d'environnement lues au démarrage).

## Phase K — Kubernetes avancé ✅

### K1 — Migrations Flyway ✅

| Cas | Résultat (2026-11-20) |
|---|---|
| Base vide (CI) | V1 exécutée, Hibernate `validate` OK, 126 tests ✅ |
| Base existante (Minikube) | `Successfully baselined schema with version: 1` (type BASELINE) |
| Données | 1 utilisateur, 2 projets, 2 tâches avant et après |
| V2 (descriptions 1000 caractères) | Bug HTTP 500 reproduit, puis corrigé par migration |

### K2 — Scalabilité ✅

| Test | Résultat (2026-11-22) |
|---|---|
| 2 répliques backend | 2 pods Ready, 2 IP dans l'EndpointSlice (Flyway : démarrage simultané sans conflit) |
| `kubectl scale` frontend | 3 pods, puis retour à 2 par `kubectl apply -k` (Git = source de vérité) |
| `kubectl scale` backend à 1 | Annulé par le HPA : « below Spec.MinReplicas » → 2 |
| HPA | 2 → 4 (pic CPU au démarrage de la JVM) → 3 → 2 (« All metrics below target ») |
| Test de charge (busybox, 30 boucles sur `/api/health`) | CPU 1 % → 360 % → 2 puis 4 répliques (plafond) ; arrêt → 1 % → 3 → 2 après 2 min de stabilisation (`docs/k8s-hpa-loadtest.log`) |

### K3 — Cycle de vie et résilience ✅

| Test | Résultat (2026-11-22/23) |
|---|---|
| Rolling update frontend (`kubectl set image`) | Pod par pod ; ReplicaSet `5c9f6cf5bc` (version déjà connue) réutilisé |
| `rollout history` / `rollout undo` | Révisions 2-4 avec change-cause ; retour à `sha-c79d2d0` |
| Déploiement raté (image inexistante) | Nouveau pod `ErrImagePull`, les 2 anciens restent `1/1` ; `undo` répare ; `diff exit=0` |
| PostgreSQL arrêté | Pods backend démarrés : `0/1`, RESTARTS 0 (readiness) ; pods en démarrage : `CrashLoopBackOff` ; retour automatique après rétablissement |
| Arrêt complet du cluster | Redémarrages désordonnés (backend sans base, nginx sans DNS), puis convergence sans intervention |
| Dérive `replicas: 0` | `kubectl diff` : `0 → 1` ; restaurée par `kubectl apply -k` |
| Pod `postgres-0` supprimé | Recréé avec le même nom et le même PVC (`2d23h`) ; 3 projets intacts |

Leçons : un rollback d'urgence (`rollout undo`) ne remplace pas une correction dans Git ; les événements Kubernetes expirent au bout d'une heure (→ Prometheus en phase P).

### K4 — RBAC et NetworkPolicies ✅

| Test | Résultat (2026-11-23) |
|---|---|
| RBAC viewer | list pods/deployments/logs : yes · secrets, delete, patch : no · autre namespace : no |
| RBAC deployer | patch deployments : yes · create/delete deployments, secrets : no |
| Refus réel | `get secrets --as=trackr-viewer` → Forbidden |
| NetworkPolicies | 4 politiques acceptées par l'API ; non appliquées par le CNI de Minikube (test `nc` depuis voting-app : open) — voir ADR-020 |

## Phase L — Helm ✅

Chart `helm/trackr` 0.1.0 · release `trackr` dans le namespace `trackr-helm` · accès `http://trackr-helm.localhost:8088`

| Test | Résultat (2026-11-25) |
|---|---|
| `helm lint` / `helm template` | 0 échec · 21 ressources · rendu refusé sans `image.tag` (vérifié aussi en CI, job `helm`) |
| Installation (`--wait`) | Révision 1 : tous les pods 1/1, Ingress, HPA, 4 NetworkPolicies |
| Cohabitation | `trackr.local` (Kustomize) et `trackr-helm.localhost` (Helm) servis par le même contrôleur Ingress |
| Upgrade de configuration | `jwtAccessExpiration` → ConfigMap modifiée, pods backend recréés automatiquement (checksum) ; diff des manifestes : 2 lignes |
| Rollback | Révision 4 « Rollback to 2 » ; ReplicaSet de la révision 2 réutilisé |
| Upgrade raté + `--atomic` | Révision 5 `failed` → révision 6 « Rollback to 4 » automatique ; API toujours UP |

## Phase M — DevSecOps ✅

### M1 — Scan bloquant et correction des dépendances ✅

| Vérification | Résultat (2026-11-25) |
|---|---|
| Scan Trivy du dépôt (dépendances + secrets, HIGH/CRITICAL corrigeables) | Bloquant : le job `security` fait échouer `ci-status` |
| Frontend | `npm update` (npm 11) : 61 → 16 vulnérabilités, **0 HIGH/CRITICAL** ; 101 tests ✅ |
| Backend | pgjdbc → 42.7.12 (CVE-2026-42198, CVE-2026-54291) |
| Exceptions | `.trivyignore` : justification + date d'expiration obligatoires (ADR-022) |

### M2 — Scan des images et Dependabot ✅

| Vérification | Résultat |
|---|---|
| Publish | Scan Trivy de chaque image après le test de fumée, avant le push (ADR-023) |
| Dependabot | Maven, npm (groupe Angular), Docker, GitHub Actions ; hebdomadaire ; versions majeures exclues ; labels créés |

### M3 — Spring Boot 3.2.5 → 3.5.16 (PR #15) ✅

| Vérification | Résultat |
|---|---|
| Vulnérabilités Spring Security / Framework | 9 (dont 3 critiques) → corrigées |
| Dépendances alignées | `flyway-database-postgresql`, springdoc 2.8.14 |
| CI | 126 tests backend ✅, 5 checks ✅ |

### M3b — Images sans vulnérabilité HIGH/CRITICAL corrigeable (PR #16) ✅

| Vérification | Preuve | Statut |
|---|---|---|
| Couches Alpine | `apk upgrade` dans les deux Dockerfiles : 57 → 0 | ✅ |
| Jar backend | Jackson 2.21.7, Tomcat 10.1.59 : 11 CVE corrigées | ✅ |
| Exceptions | CVE-2026-47884 et CVE-2026-47890 (spring-webmvc, non exploitables, expirent le 2027-02-28) | ✅ |
| Publish | Scan Trivy des images ✅, push GHCR `sha-24866e1` | ✅ |
| Déploiement Helm | Révision 7 : Spring Boot 3.5.16, PostgreSQL 16.16 sans avertissement Flyway, 2 migrations validées | ✅ |
| Fonctionnel | Health UP, inscription et login 200 | ✅ |

### M4 — Durcissement final ✅ (PR #18)

| Vérification | Résultat (2026-11-25) |
|---|---|
| Swagger désactivé (profil `prod`) | Révision Helm 8 (`sha-f88c77e`) : `/v3/api-docs` et `/swagger-ui.html` → 404 depuis l'intérieur du pod ; 0 avertissement SpringDoc |
| Non-régression | `/api/health` UP |
| Secret scanning + push protection | Activés (`security_and_analysis` : enabled) |
| Protection `develop` et `main` | `CI status` obligatoire, appliquée aussi à l'administrateur, force-push interdit |
| Preuve | Push direct sur `develop` → `GH006: Protected branch update failed … Required status check "CI status" is expected` |

Reporté (facultatif) : job `actionlint`, `spring.jpa.open-in-view: false`, suppression de `hibernate.dialect` (problème n°15).
## Phase N — Terraform ✅ (validé en local)

Code dans `terraform/envs/dev` (région eu-west-3) · **aucune ressource AWS créée** · aucun identifiant AWS utilisé

| Composant | Contenu |
|---|---|
| Réseau | VPC 10.0.0.0/16 sur 2 zones : sous-réseaux publics, privés, base ; 1 NAT Gateway ; VPC Flow Logs (7 jours) |
| EKS | Kubernetes 1.36, nœuds managés `t3.medium` (2 à 3, AL2023) en privé ; API restreinte à des /32 ; 5 journaux du plan de contrôle ; add-ons VPC CNI, CoreDNS, kube-proxy, Pod Identity |
| ECR | `trackr-backend`, `trackr-frontend` : tags immuables, scan à l'envoi, 20 images conservées |
| RDS | PostgreSQL 16 `db.t4g.micro`, privé, chiffré, mot de passe dans Secrets Manager, protection contre la suppression |
| GitHub → AWS | Fournisseur OIDC + rôle limité à `main` : push ECR, lecture du cluster, déploiement dans le namespace `trackr` uniquement |

| Contrôle | Résultat (2026-11-27) |
|---|---|
| Versions épinglées | Terraform 1.17.2 · provider AWS 6.74.0 · modules VPC 6.9.0, EKS 21.30.2, RDS 7.2.2 · `.terraform.lock.hcl` versionné |
| `terraform validate` | ✅ Success |
| tflint v0.66.0 | ✅ 0 remarque |
| Trivy config (MEDIUM+) | 42 constats → 34 faux positifs (exemples des modules) exclus, 4 corrigés (Flow Logs, protection RDS, journaux EKS ×2), 2 exceptions datées (AWS-0040, AWS-0104) → ✅ 0 |
| Garde-fou CI | Job `terraform` (fmt, validate `-lockfile=readonly`, tflint, Trivy) intégré à `CI status` — GitHub Actions rétabli le 2026-11-28, résultat CI à confirmer |

`terraform plan` nécessite des identifiants AWS (lecture seule, gratuit) : reporté en phase T.

## Phase O — Ansible 🔄 (code et CI finalisés, exécution réelle à valider)

Automatisation de la préparation de l'environnement local et du déploiement de Trackr sur Minikube (`ansible/`).

| Composant | Description |
|---|---|
| Inventaire | `localhost` (connexion locale) ; modules exécutés avec le Python d'`ansible-playbook` (`ansible_playbook_python`) |
| Rôle `workstation` | Vérification des outils (Docker, kubectl, Minikube, Helm) |
| Rôle `trackr_local` | Minikube démarré s'il est arrêté, addons `ingress` et `metrics-server` activés seulement s'ils sont désactivés, contrôle du contexte `minikube`, namespace, Secrets, release Helm |
| Secrets | Ansible Vault (`group_vars/all/vault.yml`, chiffré AES256) ; Secrets Kubernetes `trackr-db-credentials` et `trackr-backend-secrets` écrits en `data` + `b64encode`, `no_log: true` |
| Helm | Release `trackr`, namespace `trackr-helm`, `values-local.yaml` + `image.tag=sha-f88c77e` ; `reset_values: true`, `reuse_values: false`, `wait`, `atomic`, timeout 10 min |
| Versions (`ansible/requirements.txt`, `requirements.yml`) | ansible-core 2.21.6 · ansible-lint 26.11.1 · client Python kubernetes 37.0.3 · kubernetes.core 6.6.0 · Helm 3.22.1 · Helm Diff 3.15.15 · Python 3.12.3 |

### Corrections de l'audit (2026-11-29)

| Problème | Correction |
|---|---|
| kubernetes.core 6.6.0 exige `kubernetes>=24.2.0` ; les modules tournaient avec `/usr/bin/python3` (paquet apt 22.6.0) | Interpréteur = Python d'Ansible (venv/pipx) ; dépendances Python épinglées dans `ansible/requirements.txt` |
| `stringData` : l'API ne stocke que `data`, le module signale donc une modification à chaque exécution | `data` + `b64encode` |
| Le contexte *courant* devait être `minikube` alors que chaque tâche passe `context:` explicitement | Vérification de l'**existence** du contexte ; le contexte courant n'est ni exigé ni modifié |
| CI : `pip install` dans le Python système, aucun timeout | venv dans `$RUNNER_TEMP`, installation depuis `requirements.txt`, `timeout-minutes: 10`, `ansible-lint --profile production` |
| `.gitignore` | Ajout de `.vault-pass*` et `*.vault-pass` |

### Résultats de validation (2026-11-29)

| Vérification | Résultat |
|---|---|
| `ansible-playbook site.yml --syntax-check` | ✅ Réussi |
| `ansible-lint --profile production` | ✅ 0 failure, 0 warning (avertissements de déchiffrement du Vault sans mot de passe : attendus) |
| Vault | ✅ Chiffré dans tous les commits ; aucun fichier de mot de passe suivi par Git |
| actionlint 1.7.7 (`ci.yml`) | ✅ Aucune remarque |
| `helm diff upgrade --reset-values` (values-local + `sha-f88c77e`) | ✅ Aucune différence avec la révision 8 |
| Job CI `ansible` intégré à `CI status` (6 jobs obligatoires) | ✅ PR #23 |
| Cohérence Vault ↔ Secrets Kubernetes | ⏳ Non vérifiée : mot de passe Vault non fourni |
| Simulation `--check --diff` | ⏳ Non exécutée (Vault) |
| Déploiement réel | ⏳ Non exécuté (Vault) |
| Pods, Services, Ingress, HPA, PVC et `/api/health` | ⏳ Non vérifiés |
| Idempotence (2ᵉ exécution `changed=0`) | ⏳ Non vérifiée |

Voir ADR-028.

### Commandes utiles

```bash
cd ansible
pipx install ansible-core==2.21.6 && pipx inject ansible-core kubernetes==37.0.3   # ou : pip install -r requirements.txt dans un venv
ansible-galaxy collection install -r requirements.yml
helm plugin install https://github.com/databus23/helm-diff --version v3.15.15

# Mot de passe Vault hors du dépôt, saisi sans écho
read -rs -p "Mot de passe Vault : " P && printf '%s' "$P" > ~/.trackr-vault-pass && chmod 600 ~/.trackr-vault-pass && unset P

ansible-playbook site.yml --syntax-check
ansible-lint --profile production
ansible-playbook site.yml --vault-password-file ~/.trackr-vault-pass --check --diff
ansible-playbook site.yml --vault-password-file ~/.trackr-vault-pass          # déploiement
ansible-playbook site.yml --vault-password-file ~/.trackr-vault-pass          # idempotence : changed=0 attendu
rm -f ~/.trackr-vault-pass
```

### Limites

- Environnement neuf : Minikube démarré avec le driver `docker` et ses ressources par défaut ; l'image `sha-f88c77e` doit être accessible depuis GHCR.
- En `--check`, Minikube et les addons ne sont ni démarrés ni activés : la simulation suppose un cluster déjà en marche.
- Les valeurs du Vault doivent être **identiques** aux identifiants de la base PostgreSQL existante (PVC conservé) : une valeur différente casserait la connexion du backend. Toute rotation se fait d'abord dans PostgreSQL (`ALTER USER`), puis dans le Vault.
- Si des secrets réels ont été exposés auparavant (journaux, historique du terminal), ils doivent être renouvelés selon cette procédure.

## Phase P — Monitoring et observabilité 🔄

Stack `kube-prometheus-stack` 94.2.2 · release `monitoring` · namespace `monitoring`.

| Vérification | Résultat (2026-11-29) |
|---|---|
| Installation Helm | ✅ Release déployée (révision 4 observée) |
| Prometheus, Grafana, Alertmanager | ✅ Stack opérationnelle lors de la vérification |
| CPU et RAM Kubernetes | ✅ Cinq pods Trackr visualisés avec PromQL adapté |
| Actuator et Micrometer | ✅ Dépendances et exposition configurées |
| ServiceMonitor | ✅ `trackr-backend` créé dans `trackr-helm`, port `http` |
| Targets backend | ✅ 2/2 UP (`/actuator/prometheus`) |
| Métriques applicatives | ✅ HTTP (histogrammes inclus), JVM et HikariCP disponibles |
| Ingress | ✅ `/api/health` : 200 UP ; `/actuator/prometheus` : HTML frontend, aucune métrique sur cette route |
| NetworkPolicy dédiée | 🔄 Modification prévue ; configuration finale à confirmer, efficacité non testable avec le CNI actuel |
| Script de déploiement | 🔄 Création lancée ; contenu complet et syntaxe à confirmer |
| CI et merge P | ⏳ Preuves non fournies |

Limites : certaines Recording Rules cAdvisor restent vides en raison des labels manquants sur les séries observées. Les métriques agrégées par pod sont disponibles. Les identifiants Grafana restent dans un Secret Kubernetes externe. Voir ADR-029.

## Phase Q — Dashboards Grafana et alertes 🔄

Branche de travail `feat/grafana-dashboards` créée depuis `develop`. Dashboard cible : **Trackr - Monitoring & Observability** (UID `trackr-overview`), 24 panneaux en cinq sections.

| Étape | État |
|---|---|
| Q1 — Branche et répertoires | ✅ Créés |
| Q2 — Inventaire des métriques | ✅ HTTP, histogrammes P95/P99, JVM, HikariCP et datasource identifiés |
| Q3–Q5 — Dashboard | 🔄 Générateur fourni ; rendu réel à confirmer |
| Q6 — Provisioning | 🔄 ConfigMap labellisée `grafana_dashboard=1` et script prévus ; chargement à confirmer |
| Q7 — Alertes | 🔄 Huit règles proposées ; chargement et santé à confirmer |
| Q8 — Tests | ⏳ Déclenchement de `TrackrTestAlert`, réception Alertmanager et suppression à confirmer |
| Q9 — CI et documentation | 🔄 ADR-030 documentée ; validation CI à confirmer |
| Q10 — Git | ⏳ Commit, push, CI verte et merge dans `yasminehaba/Trackr` à confirmer |

### Configuration cible

- `monitoring/dashboards/trackr-overview.json` : disponibilité, infrastructure, HTTP, JVM et pool HikariCP.
- `monitoring/alerts/trackr-alerts.yaml` : backend indisponible, répliques insuffisantes, CPU, RAM, redémarrages, erreurs HTTP 5xx, latence P95 et saturation du pool.
- `scripts/deploy-dashboards.sh` : provisioning du dashboard et application des règles.
- CI : validation syntaxique JSON/YAML/Bash et présence des huit règles ; ne remplace pas les tests PromQL ni les tests de réception.
- Seuils initiaux à ajuster ; HikariCP ne couvre pas toutes les performances internes de PostgreSQL ; notifications externes non configurées.

Voir ADR-030.

## Problèmes connus

| # | Problème | Gravité | État |
|---|---|---|---|
| 1 | L'image frontend prod sert `index.html` de nginx ; Angular produit `index.csr.html` | 🔴 | ✅ Corrigé (E) |
| 2 | Aucune migration de base (`ddl-auto: update` en prod) | 🔴 | ✅ Corrigé (Flyway, K1) |
| 3 | URL de l'API figée au build : image non portable entre environnements | 🔴 | ✅ Corrigé (`/api` relatif, E) |
| 4 | Rate limiting en mémoire par pod ; `X-Forwarded-For` accepté sans contrôle | 🟠 | En-tête neutralisé par nginx (E) ; stockage partagé (Redis) encore à faire |
| 5 | Pas de sondes liveness/readiness ni de métriques Prometheus | 🟠 | ✅ Sondes (I) et collecte Prometheus (P : deux targets UP) |
| 6 | 12 vulnérabilités npm (1 critique, 7 élevées) | 🟠 | ✅ 0 HIGH/CRITICAL (M1) ; 16 modérées acceptées (outillage de build, ADR-022) |
| 7 | PostgreSQL 15 en Compose, 16 en CI | 🟡 | ✅ Corrigé (E) |
| 8 | CI limitée à `main`, sans `permissions`, sans rapports, sans build | 🟡 | ✅ Corrigé (D) |
| 9 | Swagger public en production | 🟡 | ✅ Corrigé (M4) |
| 10 | Spring Boot hors support open source | 🟡 | 3.5.16 (M3), dernière version OSS 3.x ; migration vers 4.x = chantier applicatif hors périmètre |
| 11 | Le formulaire de connexion affiche « Invalid email or password » pour toute erreur sans champ `message` (429, 403 CORS) ; le backend renvoie aussi **400** (et non 401) pour des identifiants invalides | 🟡 | Bug applicatif documenté, hors périmètre DevOps |
| 12 | Derrière un proxy/port-forward, plusieurs clients partagent la même IP pour le rate limiting | 🟠 | Ouvert (lié au n°4) |
| 13 | Flyway 9.22 non certifié pour PostgreSQL 16 — avertissement au démarrage | 🟡 | ✅ Corrigé (Flyway 11 via Spring Boot 3.5, M3) |
| 14 | Descriptions > 255 caractères → HTTP 500 (validation API à 1000) | 🟠 | ✅ Corrigé (migration V2, K1) |
| 15 | Avertissements au démarrage : `open-in-view` actif, `hibernate.dialect` superflu | 🟡 | M4 |
| 16 | NetworkPolicies non appliquées par le CNI de Minikube | 🟡 | Documenté (ADR-020) ; appliquées sur EKS (phase W) |
| 17 | GitHub Actions désactivé sur le dépôt depuis le 2026-11-26 (HTTP 422 « Actions has been disabled ») : plus aucune PR fusionnable (protection de branche) | ✅ | Rétabli le 2026-11-28 |

Problème local résolu : le port 8080 était occupé par le listener Oracle (`TNSLSNR`) sur la machine de développement ; Oracle a été arrêté.

## Prochaine action recommandée

1. Clôturer P : confirmer le script, la configuration réseau versionnée, la CI et le merge.
2. Clôturer Q : vérifier le dashboard dans Grafana, les huit règles dans Prometheus, le test Alertmanager et sa suppression, puis la CI et le merge dans le fork personnel.
3. Ne pas oublier la validation locale de la phase O, toujours ouverte.

### Validation Ansible restante

Terminer la validation locale de la phase O avec le mot de passe Vault : cohérence Vault ↔ Secrets (sans afficher les valeurs), `--check --diff`, déploiement, vérification des ressources et de `/api/health`, puis seconde exécution (`changed=0`). La phase O ne sera marquée ✅ qu'après ces preuves.

Aucune ressource AWS ne doit être créée avant validation locale et accord explicite sur les coûts (ADR-007).
## Phase R — Centralized Logging

| Composant | Statut |
|---|---|
| Loki SingleBinary | ✅ Déployé |
| Loki Gateway | ✅ Running |
| PVC 5 Gi | ✅ Bound |
| Grafana Alloy | À confirmer |
| Collecte des logs Trackr | À confirmer |
| Datasource Loki | À confirmer |
| Requêtes LogQL | À confirmer |
| Script de déploiement | À valider |
| CI GitHub Actions | À valider |

**Architecture :** Pods Trackr → Grafana Alloy → Loki → Grafana.

**Versions :** Loki 3.6.20 / Alloy 1.22.0.

**Statut :** Validation finale en cours.

Voir ADR-031.

**Prochaine phase :** S — Audit global et validation finale avant AWS.
