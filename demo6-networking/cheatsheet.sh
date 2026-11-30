# Demo 6 - OpenShift networking for containers and VMs: terminal cheat-sheet
#
# DRAFT: the commands follow the draft demo and have not been run end to end.
#
# On the presenter's laptop: common/workspace.sh demo6-networking puts this
# file, the YAML files and one session per user in ~/faa-demo/demo6-networking;
# open the terminal with
#   bash --rcfile ~/faa-demo/demo6-networking/demo.rc
#   cheat                       # all demo commands
#   cheat 3                     # only part 3
#
# Fallback, the console's web terminal (>_ icon) - fetch this file first,
# then sourcing it downloads the YAML files below and sets the project:
#   curl -sO http://slides.faa-demo.svc:8080/demo6-networking/cheatsheet.sh
#   source cheatsheet.sh
#
# Parts 1, 3, 5: user3 (edit). Parts 2 and 4 and the live migration: admin
# (creating NADs, CUDNs and migrations is not in the edit role).

# The cluster's apps domain, from the console URL (works for any user)
CONSOLE=$(oc whoami --show-console 2>/dev/null)
APPS=${CONSOLE#https://*.}
BASE=https://slides-faa-demo.$APPS/demo6-networking/files

for f in netinfo.yaml blue-net-nad.yaml netinfo-blue-net.patch.yaml tenant-udn.yaml demo-net-lan-cudn.yaml netinfo-vm.yaml netinfo-vm-lan.patch.yaml netinfo-vm-migration.yaml; do
  [ -f "$f" ] || curl -sfO "$BASE/$f" || echo "could not download $f"   # kept if already here
done
oc project demo-network >/dev/null 2>&1
NETINFO_URL=https://netinfo-demo-network.$APPS
NETINFO_UDN_URL=https://netinfo-demo-network-udn.$APPS
# net1_ip [pod]: the blue-net (net1) address of a netinfo pod - the last one
# by default, so "curl from deploy/netinfo to $(net1_ip)" usually crosses pods
net1_ip() {
  local pod=${1:-$(oc get pods -l app=netinfo -o name | tail -1)}
  oc get "$pod" -o jsonpath='{.metadata.annotations.k8s\.v1\.cni\.cncf\.io/network-status}' |
    python3 -c 'import json,sys; print([n["ips"][0] for n in json.load(sys.stdin) if n.get("interface") == "net1"][0])'
}
# udn_ip: the address of a netinfo pod in demo-network-udn on its own network
udn_ip() {
  oc get pods -n demo-network-udn -l app=netinfo -o jsonpath='{.items[0].metadata.annotations.k8s\.ovn\.org/pod-networks}' |
    python3 -c 'import json,sys; print([v["ip_address"].split("/")[0] for k, v in json.load(sys.stdin).items() if v.get("role") == "primary"][0])'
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

# ---------------------------------------------------------------- 1 - The pod network (user3)
oc get pods -l app=netinfo -o wide                 # two pods, two nodes, two subnets
curl -s $NETINFO_URL                               # eth0 only - reload: the other pod
oc get svc netinfo                                 # ClusterIP 172.30.x.x - on no interface
oc exec deploy/netinfo -- curl -s netinfo:8080     # by name: DNS -> Service -> a pod
oc exec deploy/netinfo -- cat /etc/resolv.conf     # the search domains behind the short name

# ---------------------------------------------------------------- 2 - A second network: Multus and a NAD (admin, then user3)
oc create -f blue-net-nad.yaml                     # admin: a NAD is not in the edit role
oc get net-attach-def blue-net -o yaml             # the CNI config: "type" names the plugin
oc patch deployment/netinfo --patch-file netinfo-blue-net.patch.yaml   # user3: annotation on the pod template
oc rollout status deployment/netinfo
curl -s $NETINFO_URL                               # eth0 and net1 (10.200.0.x)
oc get pods -l app=netinfo -o jsonpath='{.items[0].metadata.annotations.k8s\.v1\.cni\.cncf\.io/network-status}{"\n"}'
oc exec deploy/netinfo -- curl -s $(net1_ip):8080  # pod to pod over net1

# ---------------------------------------------------------------- 3 - A network of its own: primary UDN (user3)
oc get project demo-network-udn -o jsonpath='{.metadata.labels}{"\n"}'   # primary-user-defined-network, set at creation
oc create -f tenant-udn.yaml -n demo-network-udn   # UDNs ARE in the edit role
oc get userdefinednetwork -n demo-network-udn      # tenant-net, NetworkCreated
oc create -f netinfo.yaml -n demo-network-udn
oc rollout status deployment/netinfo -n demo-network-udn
curl -s $NETINFO_UDN_URL                           # an address from 10.210.0.0/16
oc exec -n demo-network-udn deploy/netinfo -- curl -s netinfo:8080   # Services work inside
oc exec deploy/netinfo -- curl -s -m 3 $(udn_ip):8080   # from demo-network: times out - no route

# ---------------------------------------------------------------- 4 - Onto the physical network: NMState and localnet (admin)
# Look only: the NNCPs are shared by the whole cluster - never edit them
oc get nncp
oc get nncp mapping -o yaml                        # bridge mapping localnet1 -> br-ex
oc get nns                                         # one NodeNetworkState per node
oc create -f demo-net-lan-cudn.yaml                # Localnet on localnet1, projects labelled demo6-lan=true
oc get clusteruserdefinednetwork demo-net-lan
oc get net-attach-def -n demo-network              # demo-net-lan appeared - made by the CUDN

# ---------------------------------------------------------------- 5 - Virtual machines: pod network and LAN (user3, then admin)
oc create -f netinfo-vm.yaml                       # Fedora, pod network (masquerade) + a Service
oc get vmi netinfo-vm -o wide                      # wait for Running and an IP
oc patch vm/netinfo-vm --type=merge --patch-file netinfo-vm-lan.patch.yaml   # + NIC lan on demo-net-lan
oc get vmi netinfo-vm -o jsonpath='{range .status.interfaces[*]}{.name}{"  "}{.ipAddresses}{"\n"}{end}'
# laptop: ping the VM's LAN address in a second tab and leave it running
oc create -f netinfo-vm-migration.yaml             # admin: live migration is not in the edit role
oc get vmim                                        # Succeeded
oc get vmi netinfo-vm -o jsonpath='{.status.nodeName}{"\n"}{range .status.interfaces[*]}{.name}{"  "}{.ipAddresses}{"\n"}{end}'

# ---------------------------------------------------------------- 6 - When the network goes wrong
oc describe pod -l app=netinfo
oc get userdefinednetwork,net-attach-def
oc get clusteruserdefinednetwork
oc get nncp
oc get nnce
oc adm must-gather -- gather_network_logs
