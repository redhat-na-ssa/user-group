# Demo 5 - External secret management (HashiCorp Vault) - terminal cheat-sheet
#
# DRAFT: the commands follow the draft demo and have not been run end to end.
#
# On the presenter's laptop: common/workspace.sh demo5-secrets puts this file,
# the YAML files and one session per user in ~/faa-demo/demo5-secrets; open
# the terminal with
#   bash --rcfile ~/faa-demo/demo5-secrets/demo.rc
#   cheat                       # all demo commands
#   cheat 4                     # only part 4
#
# Fallback, the console's web terminal (>_ icon) - fetch this file first,
# then sourcing it downloads the YAML files below and sets the project:
#   curl -sO http://slides.faa-demo.svc:8080/demo5-secrets/cheatsheet.sh
#   source cheatsheet.sh
#
# Identities: admin (cluster admin, and Vault's admin), user3 (developer:
# edit in demo-secrets-dev, view in test, nothing in prod; may change dev's
# values in Vault) and user2 (view in demo-secrets-dev).
# Projects: demo-vault (Vault, PostgreSQL), demo-secrets-dev|test|prod (one
# guestbook each). The default project is dev; other projects are named (-n).

# The cluster's apps domain, from the console URL (works for any user)
CONSOLE=$(oc whoami --show-console 2>/dev/null)
APPS=${CONSOLE#https://*.}
BASE=https://slides-faa-demo.$APPS/demo5-secrets/files

for f in old-way-secret.yaml vault-guestbook-access.yaml guestbook-secretstores.yaml \
         guestbook-api-externalsecret.yaml guestbook-peek-prod.yaml guestbook-db-dynamic.yaml \
         guestbook-tls.yaml guestbook-route-tls.patch.yaml; do
  [ -f "$f" ] || curl -sfO "$BASE/$f" || echo "could not download $f"   # kept if already here
done
oc project demo-secrets-dev >/dev/null 2>&1
VAULT_URL=https://vault-demo-vault.$APPS
GB_DEV=https://guestbook-demo-secrets-dev.$APPS
GB_TEST=https://guestbook-demo-secrets-test.$APPS
GB_PROD=https://guestbook-demo-secrets-prod.$APPS
# vault_admin ARGS: the vault CLI in the Vault pod, with the root token
# (admin only - reads Secret vault-init), e.g.  vault_admin secrets list
vault_admin() {
  oc get secret vault-init -n demo-vault -o jsonpath='{.data.root-token}' | base64 -d |
    oc exec -i -n demo-vault vault-0 -- sh -c 'read -r VAULT_TOKEN; export VAULT_TOKEN; exec vault "$@"' vault "$@"
}
CHEATSHEET=$(realpath "${BASH_SOURCE[0]:-cheatsheet.sh}")
# cheat: every part from the first section header on; cheat N: part N only
cheat() {
  if [ -n "$1" ]; then
    awk -v n="$1" '/^# -----/ { show = ($3 == n) } show' "$CHEATSHEET"
  else
    sed -n '/^# -----/,$p' "$CHEATSHEET" | less
  fi
}
return 0 2>/dev/null || true

# ---------------------------------------------------------------- 1 - The old way (user3, then user2)
# Browser: open dev's guestbook (echo $GB_DEV prints its URL). Its top box:
#   Database user guestbook_dev - a long-lived login from a Secret made by hand
#   API key (not set) - Secret guestbook-api doesn't exist yet; the Deployment
#   refers to it as optional, so the pod runs without it (no error)
echo $GB_DEV                                       # laptop: the dev guestbook's URL
oc get secret guestbook-db -o yaml                 # data: base64 - not encrypted
oc extract secret/guestbook-db --to=-              # anyone with edit can read the password
# Console (user3): Secrets -> Create -> Key/value secret: guestbook-api, key api-key, value dev-api-key-0001
oc create secret generic guestbook-api --from-literal=api-key=dev-api-key-0001 --dry-run=client -o yaml   # the YAML people commit
cat old-way-secret.yaml
echo -n ZGV2LWFwaS1rZXktMDAwMQ== | base64 -d; echo   # the api-key from old-way-secret.yaml: "secret" from Git
oc rollout restart deployment/guestbook            # the app reads env vars only at start: restart, then the page shows the key
# user2: view may read the app's settings, not its Secrets
oc get configmap guestbook-config -o yaml          # ConfigMap: not secret - fine
oc get secret guestbook-db                         # Forbidden

# ---------------------------------------------------------------- 2 - Tour of the secret manager (admin)
echo $VAULT_URL                                    # Vault UI - sign in with the root token:
oc extract secret/vault-init -n demo-vault --keys=root-token --to=-   # DEMO ONLY - never next to Vault
vault_admin status                                 # Sealed false, Storage Type file
vault_admin secrets list                           # dev/ test/ prod/ database/ pki/
vault_admin auth list                              # kubernetes/ userpass/
vault_admin kv get dev/guestbook/config            # versioned values
helm list -n demo-vault                            # laptop: the Helm release (console: Helm, as admin)
oc get pods,pvc -n demo-vault

# ---------------------------------------------------------------- 3 - Connect OpenShift to Vault, as code (admin)
cat vault-guestbook-access.yaml                    # a policy + a login role per environment
oc create -f vault-guestbook-access.yaml
oc get policies.redhatcop.redhat.io,kubernetesauthengineroles -n demo-vault   # ReconcileSuccessful
vault_admin policy read guestbook-prod             # what the operator wrote into Vault
vault_admin read auth/kubernetes/role/guestbook-prod   # only SA guestbook-vault in demo-secrets-prod
oc create -f guestbook-secretstores.yaml
oc get secretstores -A                             # STATUS Valid, READY True - one per environment

# ---------------------------------------------------------------- 4 - Same app, different values per environment (user3, then admin)
oc delete secret guestbook-api                     # retire the hand-made one
cat guestbook-api-externalsecret.yaml              # no namespace, no value: just the key's name
oc create -f guestbook-api-externalsecret.yaml
oc get externalsecret guestbook-api                # SecretSynced
oc extract secret/guestbook-api --to=-             # dev-api-key-1001 - from Vault's dev/ store
oc rollout restart deployment/guestbook
# admin: the same file in test and prod
oc create -f guestbook-api-externalsecret.yaml -n demo-secrets-test
oc create -f guestbook-api-externalsecret.yaml -n demo-secrets-prod
oc rollout restart deployment/guestbook -n demo-secrets-test
oc rollout restart deployment/guestbook -n demo-secrets-prod
# user3: try to read prod's values from dev
oc create -f guestbook-peek-prod.yaml
oc get externalsecret peek-prod                    # SecretSyncedError
oc describe externalsecret peek-prod | tail -4     # 403 permission denied - dev's policy
oc delete -f guestbook-peek-prod.yaml
# Vault UI (user3, Method: Username, user3/welcome1): dev/ yes - prod/ permission denied

# ---------------------------------------------------------------- 5 - Rotating a secret (user3, then admin)
# Vault UI (user3): dev/ -> guestbook/config -> Create new version: api-key = dev-api-key-1002
oc get externalsecret guestbook-api                # REFRESHED within a minute
oc extract secret/guestbook-api --to=-             # dev-api-key-1002
# Browser $GB_DEV: "API key - file" changes (about a minute), "env var" does not
oc annotate deployment/guestbook secret.reloader.stakater.com/reload=guestbook-api
# Vault UI (user3): Create new version: api-key = dev-api-key-1003 -> Reloader restarts the pod
oc get pods -w                                     # new pod (Ctrl-C) - both values match now
# admin: the same from the CLI, and who restarted it
vault_admin kv patch dev/guestbook/config api-key=dev-api-key-1004
oc logs -n demo-secrets-dev deployment/reloader-reloader --tail=5

# ---------------------------------------------------------------- 6 - Database logins from Vault (admin)
cat guestbook-db-dynamic.yaml                      # a generator + an ExternalSecret per environment
oc create -f guestbook-db-dynamic.yaml
oc get externalsecret guestbook-db -n demo-secrets-prod   # SecretSynced, refresh every 2m
oc extract secret/guestbook-db -n demo-secrets-prod --to=-   # v-kubernetes-guestbook-prod-...
# Browser $GB_PROD: "Database user" changes every 2-3 minutes, no restart
oc get pods -n demo-secrets-prod                   # same pod, no restarts
vault_admin list sys/leases/lookup/database/creds/guestbook-prod   # one lease per login handed out
oc exec -n demo-vault deployment/postgresql -- psql -c '\du' | grep -E 'v-|guestbook'   # short-lived users, VALID UNTIL

# ---------------------------------------------------------------- 7 - TLS certificates from Vault (admin)
cat guestbook-tls.yaml                             # Issuer (Vault PKI) + Certificate: 1h, renewed at 55m left
sed "s/APPS_DOMAIN/$APPS/" guestbook-tls.yaml | oc create -n demo-secrets-prod -f -
oc get certificate guestbook-tls -n demo-secrets-prod   # READY True
oc patch route guestbook -n demo-secrets-prod --type=merge --patch-file=guestbook-route-tls.patch.yaml
curl -skv $GB_PROD/healthz 2>&1 | grep -E 'subject:|issuer:|expire date:'   # issuer: Demo Vault CA
oc get certificaterequests -n demo-secrets-prod    # one more every ~5 minutes
vault_admin list pki/certs                         # every certificate Vault signed
