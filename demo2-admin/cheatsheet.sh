# Demo 2 - OpenShift admin: identity and access - terminal cheat-sheet
#
# DRAFT: the commands follow the draft demo and have not been run end to end.
#
# On the presenter's laptop: common/workspace.sh demo2-admin puts this file,
# the YAML files and one session per user in ~/faa-demo/demo2-admin; open the
# terminal with
#   bash --rcfile ~/faa-demo/demo2-admin/demo.rc
#   cheat                       # all demo commands
#   cheat 3                     # only part 3
#
# Fallback, the console's web terminal (>_ icon) - fetch this file first,
# then sourcing it downloads the YAML files below and sets the project:
#   curl -sO http://slides.faa-demo.svc:8080/demo2-admin/cheatsheet.sh
#   source cheatsheet.sh
#
# Identities: admin (cluster admin, htpasswd), dev1 (developer) and ops1
# (operations) - both from the demo directory (LDAP, laid out like IdM). dev1 and ops1 start with
# NO access to demo-admin: their commands name the project (-n demo-admin)
# because "oc project" only works once they can see it.

# The cluster's apps domain, from the console URL (works for any user)
CONSOLE=$(oc whoami --show-console 2>/dev/null)
APPS=${CONSOLE#https://*.}
BASE=https://slides-faa-demo.$APPS/demo2-admin/files

for f in demo-directory-idp.yaml unlock-ops1.ldif team-ops-view.yaml pod-restarter.yaml team-ops-cluster-reader.yaml legacy-app.yaml legacy-app-sa.yaml legacy-app-anyuid.yaml legacy-app-sa.patch.yaml dev1-to-ops.ldif; do
  [ -f "$f" ] || curl -sfO "$BASE/$f" || echo "could not download $f"   # kept if already here
done
oc project demo-admin >/dev/null 2>&1
WEBAPP_URL=https://webapp-demo-admin.$APPS
API=$(oc whoami --show-server 2>/dev/null)
# dir_admin TOOL ARGS: run an LDAP tool (ldapsearch, ldapmodify) in the
# directory pod as the directory admin (cn=Directory Manager), e.g.
#   dir_admin ldapsearch -b cn=config -s base passwordLockout
#   dir_admin ldapmodify < unlock-ops1.ldif
# The password is copied to a private temp file in the pod (the LDAP tools
# warn about the group-readable Secret file).
dir_admin() {
  local tool=$1; shift
  local fmt=; [ "$tool" = ldapsearch ] && fmt=-LLL
  oc exec -i -n demo-idm deploy/directory -- sh -c '
    f=$(mktemp); cat /run/secrets/directory-admin/password > "$f"
    t=$1; shift; "$t" -y "$f" "$@"; rc=$?; rm -f "$f"; exit $rc' \
    dir_admin "$tool" $fmt -x -H ldap://localhost:3389 -D "cn=Directory Manager" "$@"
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

# ---------------------------------------------------------------- 1 - Two ways in: identity providers (admin, then dev1)
oc get oauth cluster -o jsonpath='{range .spec.identityProviders[*]}{.name}{"  "}{.type}{"\n"}{end}'   # htpasswd + the directory
cat demo-directory-idp.yaml                        # what setup added: an LDAP provider, a read-only bind account
oc get users                                       # dev1, ops1: made at their first login
oc get identities                                  # directory logins: provider + a long encoded id
oc get user dev1 -o jsonpath='{.identities[0]}{"\n"}'   # demo-directory:dWlk... - which door, which entry
oc get identities -o go-template='{{range .items}}{{if eq .providerName "demo-directory"}}{{.user.name}}  {{base64decode .providerUserName}}{{"\n"}}{{end}}{{end}}'   # decoded: each user's DN
dir_admin ldapsearch -b uid=dev1,cn=users,cn=accounts,dc=demo,dc=example -s base cn mail   # that entry: Dana Developer
oc whoami                                          # dev1: logged in through the directory
oc get projects                                    # only openshift-virtualization-os-images: shared VM boot images
oc auth can-i create projectrequests               # yes: any logged-in user may create a project

# ---------------------------------------------------------------- 2 - The directory's rules apply: password policy (admin)
dir_admin ldapsearch -b cn=config -s base passwordLockout passwordMaxFailure passwordLockoutDuration   # 3 failures: locked 10 min
# console, ops1's private window: demo-directory, ops1 with a wrong password 3 times, then welcome1 - refused
for i in 1 2 3; do oc login "$API" --kubeconfig=locktest.kubeconfig -u ops1 -p wrong-password >/dev/null 2>&1; done   # laptop: the same from the CLI
oc login "$API" --kubeconfig=locktest.kubeconfig -u ops1 -p welcome1   # laptop: InternalError 500 - right password, locked account
oc logs -n openshift-authentication -l app=oauth-openshift --since=10m | grep ops1   # why: "Exceed password retry limit" - the directory said no
dir_admin ldapsearch -b cn=users,cn=accounts,dc=demo,dc=example "(uid=ops1)" passwordRetryCount accountUnlockTime   # locked until ...
dir_admin ldapmodify < unlock-ops1.ldif            # the directory admin unlocks (IdM: ipa user-unlock ops1)
oc login "$API" --kubeconfig=locktest.kubeconfig -u ops1 -p welcome1; rm -f locktest.kubeconfig   # laptop: in again

# ---------------------------------------------------------------- 3 - Groups come from the directory (admin)
oc get groups                                      # none yet
oc get cronjob ldap-group-sync -n demo-idm         # the sync, as a CronJob - suspended, we run it by hand
oc get configmap ldap-group-sync -n demo-idm -o jsonpath='{.data.ldap-sync\.yaml}'   # which directory, which groups, bind account
oc create job --from=cronjob/ldap-group-sync sync-1 -n demo-idm
oc wait --for=condition=complete job/sync-1 -n demo-idm --timeout=90s
oc logs job/sync-1 -n demo-idm                     # group/team-dev, group/team-ops
oc get groups                                      # team-dev: dev1, dev2 - team-ops: ops1
oc get group team-dev -o jsonpath='{.metadata.annotations.openshift\.io/ldap\.uid}{"\n"}'   # its DN in the directory
oc get group team-dev -o yaml                      # annotations: directory URL, DN, last sync

# ---------------------------------------------------------------- 4 - Access to a project, by team (admin, then dev1)
# console: Projects -> demo-admin -> Role bindings -> Create binding:
#   name team-dev-edit, role edit, subject Group team-dev
#   (the same as: oc create rolebinding team-dev-edit -n demo-admin --clusterrole=edit --group=team-dev)
oc get rolebindings -n demo-admin -o wide          # team-dev-edit: group team-dev, edit
cat team-ops-view.yaml                             # name, role, subject - the same four boxes
oc create -f team-ops-view.yaml -n demo-admin      # the same for team-ops, as code: view
oc get rolebindings -A -o wide | grep -w team-ops  # the team's side: what team-ops has, everywhere
oc adm policy who-can patch deployments -n demo-admin   # users, groups, service accounts
oc get projects                                    # dev1: demo-admin appears
oc auth can-i patch deployments -n demo-admin      # yes - edit, through team-dev
oc scale deployment/webapp --replicas=3 -n demo-admin
oc auth can-i create rolebindings -n demo-admin    # no - edit can't give access away
oc get rolebindings -n demo-admin                  # dev1: Forbidden - can't even see who has access

# ---------------------------------------------------------------- 5 - A role of our own (admin, then ops1)
oc create -f pod-restarter.yaml -n demo-admin      # ClusterRole pod-restarter + a RoleBinding for team-ops here
oc describe clusterrole pod-restarter              # pods: delete; deployments/scale: patch; nothing else
oc auth can-i delete pods -n demo-admin            # ops1: yes
oc delete pod -l app=webapp -n demo-admin          # a restart: the Deployment makes new pods
oc scale deployment/webapp --replicas=2 -n demo-admin
oc set env deployment/webapp DEBUG=1 -n demo-admin   # Forbidden: changing the app is not in the role
oc get secrets -n demo-admin                       # Forbidden: neither is reading Secrets

# ---------------------------------------------------------------- 6 - Rights for the whole cluster (ops1, then admin)
oc get nodes                                       # Forbidden: project roles stop at the project
oc create -f team-ops-cluster-reader.yaml          # admin: a ClusterRoleBinding - no namespace, everywhere
oc adm policy who-can get nodes                    # cluster-reader, via group team-ops
oc get clusterrolebinding self-provisioners -o wide   # look only: who may create projects - everybody
oc get nodes                                       # ops1: works now
oc get projects                                    # every project - read only
oc get secrets -n demo-idm                         # Forbidden: cluster-reader leaves Secrets out

# ---------------------------------------------------------------- 7 - Applications have identities too (dev1, then admin)
oc create -f legacy-app.yaml -n demo-admin         # an old app that insists on running as root
oc get pods -l app=legacy-app -n demo-admin        # no pods
oc describe replicaset -l app=legacy-app -n demo-admin | tail -4   # unable to validate against any security context constraint
oc create -f legacy-app-sa.yaml -n demo-admin      # an identity of its own: edit may do that
oc create -f legacy-app-anyuid.yaml -n demo-admin  # Forbidden: dev1 can't hand out a right they don't have
oc create -f legacy-app-anyuid.yaml -n demo-admin  # admin: SCC anyuid for this service account, this project
oc patch deployment/legacy-app -n demo-admin --patch-file legacy-app-sa.patch.yaml   # dev1: run as that identity
oc get pods -l app=legacy-app -n demo-admin -o jsonpath='{.items[*].metadata.annotations.openshift\.io/scc}{"\n"}'   # anyuid
oc logs deployment/legacy-app -n demo-admin        # running as: uid=0(root)
oc get pods -l app=webapp -n demo-admin -o jsonpath='{.items[0].metadata.annotations.openshift\.io/scc}{"\n"}'   # restricted-v2: everything else

# ---------------------------------------------------------------- 8 - Someone changes jobs (admin, then dev1)
# the directory admin's change - in real life, the IdM / Active Directory console
dir_admin ldapmodify < dev1-to-ops.ldif            # moves dev1 out of team-dev, into team-ops
oc get groups                                      # not yet - OpenShift learns at the next sync
oc create job --from=cronjob/ldap-group-sync sync-2 -n demo-idm
oc wait --for=condition=complete job/sync-2 -n demo-idm --timeout=90s
oc get groups                                      # team-dev: dev2 - team-ops: ops1, dev1
oc auth can-i patch deployments -n demo-admin      # dev1: no - not a developer any more
oc auth can-i delete pods -n demo-admin            # yes - pod-restarter, through team-ops
oc get nodes                                       # yes - cluster-reader, through team-ops

# ---------------------------------------------------------------- 9 - Optional: running the platform (admin)
# Look only - nothing here starts an update or installs anything
oc get clusterversion                              # version and channel
oc adm upgrade                                     # the channel and the available updates (no --to: changes nothing)
oc get clusteroperators                            # every platform component: version, Available, Degraded
oc get subscriptions -A                            # add-on operators: their own channels and approval
oc get csv -n openshift-operators                  # installed operator versions
oc get imagedigestmirrorset,imagetagmirrorset      # mirror registry settings (none on a connected cluster)
oc get prometheusrules -A --no-headers | wc -l     # alert rules shipped with the platform
oc -n openshift-monitoring get configmap cluster-monitoring-config -o yaml   # user workload monitoring on?

# ---------------------------------------------------------------- 10 - When access goes wrong
oc whoami; oc get user "~" -o yaml                 # who am I, which identity, which groups
oc auth can-i --list -n demo-admin                 # everything I may do here
oc adm policy who-can delete pods -n demo-admin    # and who else may
oc get rolebindings -n demo-admin -o wide
oc get group team-ops -o yaml                      # in the group? when was it synced?
oc auth can-i delete pods -n demo-admin --as=ops1 --as-group=team-ops   # admin: try it as someone else
oc get events -n demo-admin --field-selector reason=FailedCreate   # SCC refusals
oc logs -n openshift-authentication -l app=oauth-openshift --since=10m | grep -i ops1   # admin: a failed login
