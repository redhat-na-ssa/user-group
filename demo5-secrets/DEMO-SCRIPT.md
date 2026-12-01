# Demo 5 – External secret management – presenter script

> **Scaffold (2026-11-30).** The concept slides are complete. `setup.yml` and `verify.yml` have run on the lab cluster (verify: all good); the demo parts (live steps), `reset.yml` and `teardown.yml` have not been run yet. See "Still to do".

**Length:** about 33 minutes: about 10 minutes of slides (including the 1-minute breach story before the agenda), about 22 minutes of live demo; the "never do this" cards under the breach slide are optional. The concept slides under "Secret or ConfigMap?" and "Your secret manager and OpenShift" are vertical (DOWN), so the main path stays short. The backup slide "Installing Vault on OpenShift" is one of them.
**Audience:** operations and platform admins and some developers, who have seen demo 1 (fundamentals, the guestbook). Many already run a secret manager, or are choosing one.
**Takeaway:** a Secret is not a safe; base64 is not encryption. Keep the values in a secret manager, put only a reference (ExternalSecret) in the cluster and in Git, and give each project its own login to the manager so environments can't read each other's values. Rotation then happens in one place: apps that read files follow at once, apps that read env vars need a restart (Reloader). Even better: credentials nobody chose (database logins from Vault) and certificates that renew themselves (cert-manager).

The speaker notes on each demo slide have the clicks and commands. `cheatsheet.sh` has the same commands by part (`cheat 4`).

---

## What the brief asked for, and where

| Brief | Where |
|---|---|
| Create/use secrets vs "the old fashioned way" | Part 1 (old way) → Parts 3, 4 |
| What belongs in a Secret, what's fine in a ConfigMap | Concept "Secret or ConfigMap?" + DOWN slides; Part 1 (user2) |
| Different management policies per environment (dev, test, prod) | Part 4: user3 may change dev's values only; prod: admin only, shorter database leases |
| Each deployment gets different values per environment | Part 4: one ExternalSecret file, three projects, three values |
| Rotation, and applications made aware / cycled | Part 5 (file vs env var, Reloader), Part 6 (database logins every 2 minutes) |
| Credentials secrets | Parts 1, 4, 6 |
| TLS certificates | Part 7 (Vault PKI + cert-manager, Route `externalCertificate`) |
| How to install a secret manager on OpenShift | Backup slide (DOWN under "Your secret manager and OpenShift") |

## The premise

The customer already has a secret manager. We use **HashiCorp Vault** as the stand-in; the OpenShift side - the External Secrets operator, cert-manager - works the same with CyberArk, AWS Secrets Manager, Azure Key Vault and others. Vault is installed before the session (no waiting on installs), and everything is shown in a GUI - the Vault UI and the OpenShift console - with the CLI as the "same, as code" view.

## What runs where

| Project | What | Made by |
|---|---|---|
| `demo-vault` | Vault (Helm chart `hashicorp/vault`, standalone, file storage on a 1Gi PVC, UI + Route, injector off) | setup |
| | `ProjectHelmChartRepository` hashicorp (the chart in this project's Developer Catalog) | setup |
| | Secret `vault-init`: unseal key + root token (**demo only** - never next to Vault) | setup |
| | Vault's configuration as Vault Config Operator objects: KV v2 stores `dev/`, `test/`, `prod/`; `database/` engine + roles `guestbook-<env>`; `pki/` root CA "Demo Vault CA" + role `guestbook`; `userpass/` + user3; policies `developer-dev`, `cert-manager-prod`; login role `cert-manager-prod` | setup (`templates/vault-config.yaml.j2`) |
| | The guestbook's policies and login roles `guestbook-<env>` | **Part 3** (`manifests/vault-guestbook-access.yaml`) |
| | PostgreSQL 15: databases `guestbook_<env>`, owned by role `guestbook_<env>` (also the old-way login); role `vault` creates the short-lived users | setup |
| | The guestbook image (`guestbook-secrets`, built from Gitea `ocpdemo/guestbook-secrets` = `demo5-secrets/app`) | setup |
| `demo-secrets-dev` / `-test` / `-prod` | guestbook (1 pod), ConfigMap `guestbook-config` (env name, colour, DB host), Secret `guestbook-db` - the old-way login, made by setup | setup |
| | SA `guestbook-vault` + SecretStore `vault` | **Part 3** |
| | ExternalSecret `guestbook-api` → Secret `guestbook-api` | **Part 4** |
| | VaultDynamicSecret + ExternalSecret `guestbook-db` (Merge into the existing Secret) | **Part 6** |
| `demo-secrets-dev` only | Reloader (Helm chart `stakater/reloader`, `watchGlobally: false`: a Role, no ClusterRole) | setup |
| `demo-secrets-prod` only | SA `vault-issuer`, Issuer `vault`, Certificate `guestbook-tls`, Roles for cert-manager and the router | **Part 7** |

The guestbook (`app/`) is demo 1's, changed so secrets show on the page: the environment and colour (ConfigMap), the **database user** it logged in as (`session_user`), the **API key twice** - as env var (read at start) and as file (read per request), masked to the last 4 characters - and the **certificate's expiry**. It reads the database login from files on every connection, so rotation needs no restart. The page reloads itself every 15 seconds.

Environments differ in policy, not only values:

| | dev | test | prod |
|---|---|---|---|
| user3 (OpenShift) | edit | view | - |
| user3 (Vault, userpass) | may change values | - | - |
| Database login lease (Part 6) | 1 h | 30 min | 10 min |
| Banner | green | yellow | red |

## Cleanup: nothing left behind

`teardown.yml` removes everything, in an order that matters:

1. **Vault Config Operator objects first.** Each has a finalizer that removes its setting from Vault. If Vault were gone first, they'd hang - and so would the namespace (Terminating forever). Teardown unseals Vault first if needed; if Vault still can't be reached, teardown drops the finalizers (the settings die with Vault's PVC anyway).
2. `helm uninstall` reloader, then vault (removes the chart's one ClusterRoleBinding, `vault-server-binding` → `system:auth-delegator`).
3. The four projects - with them Vault's PVC (Helm never deletes a StatefulSet's PVCs), PostgreSQL, the project-scoped chart repository and everything made live.
4. `ExternalSecretsConfig/cluster` - **only if setup created it** (annotation `demo5-secrets/created-by-demo`). On the lab cluster the External Secrets operator was installed but had no ExternalSecretsConfig, so nothing ran; setup starts it.
5. The Gitea repo `ocpdemo/guestbook-secrets`.
6. A leftover check that fails if any demo-labelled namespace, chart-made ClusterRole/Binding or webhook, HashiCorp chart repository or demo ExternalSecretsConfig remains.

Choices that keep the cluster clean: no Agent injector (no cluster-wide webhook), no CSI provider (no DaemonSet), only namespaced `SecretStore` and `Issuer` (no `ClusterSecretStore`/`ClusterIssuer`), a `ProjectHelmChartRepository` (not the cluster-wide `HelmChartRepository`), Reloader limited to one namespace. The shared operators (Vault Config Operator, External Secrets, cert-manager) are not changed.

`reset.yml` undoes a run in place (keeps Vault and its data): removes the live objects of Parts 1, 3-7, revokes all database leases, puts the starting values back in Vault (a new KV version), restores the old-way `guestbook-db` Secrets and each Deployment (drops the Reloader annotation), removes the Route's `externalCertificate`.

## Identities

| Who | Perspective / login | Used for |
|---|---|---|
| `admin` (cluster admin, `ADMIN_USER`) | Administrator; Vault UI with the root token | Parts 2, 3, 4 (test/prod), 6, 7 |
| `user3` (`EDIT_USER`) | Developer, demo-secrets-dev; Vault UI with userpass `user3` / `welcome1` | Parts 1, 4, 5 |
| `user2` (`VIEW_USER`) | Developer, demo-secrets-dev (view) | Part 1 (can't read Secrets) |

Browser: the console as user3 in a private window, the admin in a normal window; tabs for the three guestbooks (green, yellow, red) and the Vault UI (`https://vault-demo-vault.apps.<cluster-domain>`). Terminal: `bash --rcfile ~/faa-demo/demo5-secrets/demo.rc`; the cheat-sheet's `vault_admin` runs the vault CLI in the Vault pod with the root token.

## Before the session

```bash
.venv/bin/ansible-playbook demo5-secrets/setup.yml     # once (needs the helm CLI)
.venv/bin/ansible-playbook demo5-secrets/reset.yml     # after a rehearsal; also unseals Vault
.venv/bin/ansible-playbook demo5-secrets/verify.yml    # "All good - ready to present Demo 5"
common/workspace.sh demo5-secrets                      # shortly before (tokens expire)
```

Both playbooks have tags, to redo one section (`--list-tags` shows them):

```bash
.venv/bin/ansible-playbook demo5-secrets/setup.yml --tags vault       # new VAULT_IMAGE_TAG: upgrade, replace vault-0, unseal
.venv/bin/ansible-playbook demo5-secrets/setup.yml --tags reloader    # Reloader only
.venv/bin/ansible-playbook demo5-secrets/reset.yml --tags part6       # rewind one demo part while rehearsing
.venv/bin/ansible-playbook demo5-secrets/reset.yml --tags part7,part6 # later parts build on earlier ones: rewind back from the last
.venv/bin/ansible-playbook demo5-secrets/reset.yml --tags unseal      # only unseal Vault (after its pod restarted)
```

setup.yml tags: `preflight eso projects image vault postgresql vault-config values guestbooks reloader check`. reset.yml tags: `part1` ... `part7`, `values`. teardown.yml has none - its order matters, it always runs whole.

## The demo, part by part (~22 min)

| # | Part | Who | ~min |
|---|---|---|---|
| 1 | **The old way** - Secret `guestbook-db` (Reveal values), create `guestbook-api` by hand (restart to use it), the YAML in Git and `base64 -d`, user2: ConfigMap yes, Secret Forbidden | user3, user2 | 2 |
| 2 | **The secret manager** - Vault UI: engines, `dev/` vs `prod/` guestbook/config, versions, auth methods, policies; console: Helm release `vault` | admin | 2 |
| 3 | **Connect OpenShift to Vault, as code** - `vault-guestbook-access.yaml` (Vault Config Operator) → policies appear in the Vault UI; `guestbook-secretstores.yaml` → SecretStores Valid | admin | 4 |
| 4 | **Same app, different values** - user3 replaces the hand-made Secret with the ExternalSecret; admin applies the same file in test and prod; three pages, three keys; `guestbook-peek-prod.yaml` → 403; Vault UI as user3: dev yes, prod denied | user3, admin | 4 |
| 5 | **Rotating a secret** - new version in the Vault UI (user3) → Secret within a minute → page: file follows, env var doesn't; Reloader annotation → next change restarts the pod | user3, admin | 3 |
| 6 | **Passwords nobody knows** - `guestbook-db-dynamic.yaml`: database user changes every ~2 min without a restart; Vault leases; `\du` in PostgreSQL | admin | 4 |
| 7 | **Certificates that renew themselves** - `guestbook-tls.yaml` (Issuer = Vault PKI, Certificate 1h / renew at 55m left); Route `externalCertificate`; browser: Demo Vault CA; a new CertificateRequest every ~5 min | admin | 3 |

**The why, up front.** Before the agenda: "They had a secrets manager. Its password was in a script." - the Uber 2022 breach as publicly reported (a contractor's login, then a script on a file share with the admin password of Uber's privileged-access-management system) and the line "Your secrets will leak. What matters is whether they still work when they do." About a minute, then on to the agenda. DOWN under it, optional: six "never do this" cards, "Which of these have you seen?" (shared all-powerful logins, secrets where people look, credentials that live forever; DOWN again: more rights than needed, secrets in logs and command lines, nobody watching) - for when the room wants to talk right away, or as the first prompt at Q&A ("Remember Uber?"). Keep the 2022 story as "as publicly reported" (vendor analyses by CyberArk and GitGuardian); the 2016 Uber case in the notes is documented by the FTC (complaint and 2018 settlement).

## Talking points worth keeping

- **Vault Config Operator objects aggregate to `edit`** (as do External Secrets' and cert-manager's): any project editor may create them. What protects Vault is the Vault login role they use - `vault-admin` is bound only to service account `vault-admin` in `demo-vault`. Say this in Part 3 if the audience is security-minded.
- **One Secret, two readings** (Part 5): env vars are copied at container start; mounted Secret files are updated by the kubelet (about a minute). Apps that re-read files rotate for free; others need a restart - Reloader, or a rollout from the pipeline.
- **Rotation with a real counterpart** (Part 5): nothing checks the demo's API key, but a real partner API must accept old and new key during the switch. Concept slide "Rotating without an outage" (DOWN): add the new key on the server, roll the clients, check the logs until nobody uses the old one, then revoke. Better still: per-client credentials (Part 6) or trusting a CA (Part 7).
- **Merge vs Owner** (Parts 4, 6): `creationPolicy: Owner` - the ExternalSecret creates and owns the Secret (deleted with it); `Merge` - it writes keys into a Secret that already exists. Part 6 uses Merge so the Deployment doesn't change at all.
- **cert-manager's minimum duration is 1 hour**; the demo renews at 55 minutes left to get a new certificate about every 5 minutes. Real life: 90 days, renew at 30.
- **Licensing**: Vault is BSL 1.1 since 1.15 (2023); HashiCorp is part of IBM; OpenBao is the MPL fork. Concept slide (DOWN), only if asked.

## Still to do

- [x] setup.yml and verify.yml run on the lab cluster (2026-11-30). Fixed on the way: helm must be 3.14+ (setup checks); the Vault image is fully qualified (`docker.io/hashicorp/vault` - the short name resolved to registry.connect.redhat.com, which lacks the chart's tags); Reloader's chart pins `runAsUser: 65534`, which restricted-v2 refuses (unset in the values).
- [x] A sealed Vault answers on its Route (setup initialized and unsealed through it); Vault Config Operator mounts at the object's name and `PKISecretEngineConfig` with `path: pki` created the root "Demo Vault CA".
- [x] reset.yml (full and `--tags part6`) and verify.yml run on the lab cluster from the start state (2026-11-30).
- [ ] Run the demo parts 1-7 live, then reset.yml, verify.yml, teardown.yml (and its leftover check), setup.yml again from scratch.
- [x] Vault runs Red Hat's certified image `registry.connect.redhat.com/hashicorp/vault` (demo.env `VAULT_IMAGE`, `VAULT_IMAGE_TAG`), pulled with the cluster pull secret. The chart's StatefulSet updates OnDelete, so setup deletes vault-0 when the release changed and unseals the new pod; data stays on the PVC.
- [x] Pinned: `VAULT_IMAGE_TAG=2.2.2-ubi`, `VAULT_CHART_VERSION=0.35.0` (2026-11-30). To upgrade: change both, re-run setup (it replaces vault-0 and unseals it).
- [ ] External Secrets: the namespace of the controller's logs (troubleshooting slide says `external-secrets`); `VaultDynamicSecret` with `method: GET` on `database/creds/...`.
- [ ] Part 1: does an optional Secret volume get filled when the Secret is created after the pod started? (The rollout restart in Part 1 covers it either way.)
- [ ] Part 6: PostgreSQL `ALTER ROLE ... SET role` makes tables owned by `guestbook_<env>`; check the app's `CREATE TABLE IF NOT EXISTS` and inserts work for each new login, and that revocation (`DROP ROLE`) succeeds while a pod is connected.
- [ ] Part 7: router reading `externalCertificate` from a Secret renewed by cert-manager - check it picks up renewals without a Route change; the page's TLS line needs the optional `guestbook-tls` mount to fill in.
- [ ] Rehearse and time each part; take the backup screenshots (`images/SOURCES.md` lists them).
