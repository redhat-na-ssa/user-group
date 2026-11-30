# Demo 6 – OpenShift Networking for containers and VMs: presenter script

> **Scaffold (2026-11-30).** The concept slides and the CNI plugin slides are complete. The demo parts, automation and cheat-sheet are a first draft: the manifests pass a server-side dry run and `verify.yml`'s cluster checks pass, but nothing has been run end to end. See "Still to do".

**Length:** aim for about 32 minutes: up to 10 minutes of slides, then about 22 minutes of live demo, mostly in the console. The concept slides under "How a pod gets on the network" and the seven plugin slides are vertical (DOWN), so the main path stays short. Pick the plugins the audience cares about rather than all seven.
**Audience:** operations, many with a VMware background. They know IPv4. **Takeaway:** every pod and VM gets the OVN pod network for free; anything else is a deliberate choice. A developer can give a project its own network (UDN). The platform team decides what reaches the physical network (NAD, CUDN, NMState). For VMs, a bridge onto the existing VLAN (Linux bridge or OVN localnet) keeps "the same address as before", and keeps it through live migration.

The speaker notes on each demo slide have the clicks and commands. `cheatsheet.sh` has the same commands by part (`cheat 3`).

---

## The app: "netinfo"

The application doesn't matter, so there's no build. The pods run the stock `ubi9/python-312` image with a small script from a ConfigMap (`manifests/netinfo.yaml`). Every request returns the pod name, the node and the pod's network interfaces: name, MAC, IPv4, IPv6. Opening the Route, or running curl from another pod, shows which networks a pod is on. The script needs no packages: it reads `/sys/class/net`, uses `ioctl` for IPv4 and reads `/proc/net/if_inet6` for IPv6.

| Workload | Project | Networks | Parts |
|---|---|---|---|
| Deployment `netinfo` (2 pods, spread over nodes) | `demo-network` | pod network; + `blue-net` (NAD, OVN layer2 overlay) | 1, 2 |
| Deployment `netinfo` (same manifest) | `demo-network-udn` | primary UDN `tenant-net` (Layer2, 10.210.0.0/16) | 3 |
| VM `netinfo-vm` (Fedora container disk, 1 vCPU, 1 GiB) | `demo-network` | pod network (masquerade); + `demo-net-lan` (CUDN, Localnet) | 5 |

## Identities

| Who | Perspective | Used for |
|---|---|---|
| `admin` (cluster admin) | Administrator | NAD `blue-net` (Part 2), NNCPs and CUDN (Part 4), live migration (Part 5) |
| `user3` (edit) | Developer | netinfo, the annotation (Part 2), UDN `tenant-net` (Part 3), the VM (Part 5) |
| `user2` (view) | – | Not used yet |

Checked on the cluster (the aggregated `edit` ClusterRole): `userdefinednetworks` and `virtualmachines` are in edit. `network-attachment-definitions` and creating `virtualmachineinstancemigrations` are not. The split is a talking point: a team can make itself a private network, but which physical networks a project reaches is the platform team's decision.

## Hands off the node network

The demo cluster's node networking is shared, as ODF is in demo 4. **The demo and its automation never create or change NNCPs, bridge mappings, or the cluster's existing UDNs and NADs.** They only read them. The demo creates only its own objects: the two projects, NAD `blue-net`, UDN `tenant-net`, CUDN `demo-net-lan` (cluster-scoped, selecting only projects labelled `demo6-lan=true`) and the VM.

What's on the cluster (read on 2026-11-30, OpenShift 5.0.1, OVN-Kubernetes, cluster network 10.128.0.0/14 with /23 per node, service network 172.30.0.0/16):

| Object | What it is | Used by the demo |
|---|---|---|
| NNCP `mapping` | OVN bridge mapping `localnet1` → `br-ex` | Part 4 shows it; CUDN `demo-net-lan` uses `localnet1` |
| NNCPs `ocpnodeN-storage` | VLAN 20 on `eno5`/`enp8s0` and a macvlan shim `odf-pub-shim` per node | The macvlan slide's real example (look only) |
| NAD `openshift-storage/odf-public-net` | **macvlan** on `stor20` (VLAN 20), whereabouts IPAM | The macvlan slide's real example (look only) |
| CUDN `cudn-localnet` | Localnet on `localnet1`, IPAM disabled, projects infravms, vmtesting, infra | Not touched |
| CUDN `cudn-primary` | Layer2 primary on 192.168.11.0/24, Persistent IPAM, projects labelled `vmpurpose=infra` | Not touched |

Other operators already installed: Kubernetes NMState, MetalLB, OpenShift Virtualization.

`setup.yml` and `verify.yml` check (read-only) that the cluster runs OVN-Kubernetes and that an NNCP maps the physical network named by `LOCALNET` in `demo.env`. If the name differs on another cluster, change `demo.env` and the manifests, never the cluster.

## Preparing the cluster

```bash
.venv/bin/ansible-playbook demo6-networking/setup.yml
.venv/bin/ansible-playbook demo6-networking/verify.yml
common/workspace.sh demo6-networking      # shortly before presenting
```

Setup creates:

- project `demo-network`, labelled `demo6-lan=true`;
- project `demo-network-udn`, labelled `k8s.ovn.org/primary-user-defined-network`. The label can only be set when a namespace is created, so the project is created empty now and gets its network live in Part 3. Its pods wait until the network exists;
- the role bindings (admin user: admin, user3: edit, user2: view) in both projects;
- netinfo in `demo-network` (Part 1 state).

`reset.yml` = teardown + setup. Teardown deletes both projects, then the CUDN.

## Slides (≤ 10 min)

1. Title, Who we are, What to expect, What we will cover today.
2. **Network basics, in two minutes**: IP, DHCP, DNS, VLAN. DOWN: VLANs and trunks; Overlay network (Geneve, MTU).
3. **How a pod gets on the network**: kubelet → CRI-O → Multus → OVN-Kubernetes (eth0) + secondary plugins (net1). DOWN: OVN-Kubernetes, Multus & NAD, UserDefinedNetwork, ClusterUserDefinedNetwork, NMState & localnet.
4. **Secondary networks: the CNI plugins**: the table from the brief, as seven picture cards. DOWN: one slide per plugin (bridge, bond, host-device, ipvlan, VLAN, macvlan, TAP), each with a diagram, a use case and pros/cons, then "The plugins side by side" (the table).
5. **Virtual machines: two kinds of network**: masquerade on the pod network or a UDN vs a bridge NIC on the LAN. DOWN: "Which network for a VM?" table.
6. **Live demo: today's setup**.

## Demo (≈ 22 min, draft)

| Part | Who | What the audience sees | Time |
|---|---|---|---|
| 1 · The pod network | user3 | netinfo: eth0, pod IPs per node, Service VIP, DNS name | 3 |
| 2 · A second network | admin, then user3 | NAD `blue-net` → annotation → net1 on every pod; pod-to-pod over net1 | 5 |
| 3 · A network of its own | user3 | UDN `tenant-net` → netinfo in `demo-network-udn` → no route from `demo-network` | 5 |
| 4 · Onto the physical network | admin | NNCP `mapping` (localnet1 → br-ex), NodeNetworkState, CUDN `demo-net-lan` → NAD appears | 4 |
| 5 · Virtual machines | user3, then admin | VM on the pod network → + LAN NIC → ping from laptop → live migrate, ping survives | 5 |

Then "When the network goes wrong", the wrap-up and Q&A.

## Likely questions

- *Can we keep our VMware VLANs and IPs?* Yes, with a bridge or OVN localnet NIC on a trunked VLAN (Parts 4 and 5). The VM keeps its MAC and address, and so does a live migration.
- *Why not put everything on the LAN?* Then you lose Services, Routes, DNS-based discovery and NetworkPolicy on that NIC, and the network team firewalls every workload by IP. Use the pod network for apps and the LAN where an address really must be on the LAN.
- *MultiNetworkPolicy?* It filters secondary networks (macvlan, ipvlan, SR-IOV, OVN layer2/localnet), but not Linux bridge. It must be enabled on the cluster.
- *SR-IOV?* Fastest for VMs and pods, but it needs supporting NICs and the SR-IOV operator, and live migration has conditions. It isn't on this cluster.
- *MetalLB?* It gives `LoadBalancer` Services an address on the LAN, the other way in. It's installed on this cluster; a candidate for demo 10 (installation) or a networking follow-up.

## Still to do

- [ ] Run `setup.yml`/`verify.yml` for real, then rehearse every part; replace "DRAFT" in the speaker notes with the actual clicks and console labels (NAD "network type" names, the UDN/CUDN create forms and menu names).
- [ ] Part 2: confirm the OVN layer2 NAD config (`netAttachDefName`) and that `net1_ip` works; check whether user3 can see NADs at all (not in the edit role).
- [ ] Part 3: what netinfo shows in a primary-UDN pod (`eth0` + `ovn-udn1`?); whether the Route works to a primary-UDN Service; the `udn_ip` helper (annotation `k8s.ovn.org/pod-networks`, its `role` field).
- [ ] Part 4: is there DHCP on the `localnet1` network (the machine network, 192.168.11.0/24)? If not, give the VM a static address with cloud-init, or use a VLAN (CUDN `localnet.vlan`) with DHCP. Decide whether a VM on the machine network is acceptable, or ask for a dedicated demo VLAN on the trunk.
- [ ] Part 5: NIC hot-plug (bridge binding) or a restart; the guest agent reporting both IPs; the laptop's route to the LAN address; ping loss during migration.
- [ ] Slides: verify the IPv4-only claims (the brief: say where a feature is IPv4-only); verify the "Which network for a VM?" table on OpenShift 5.0 (MultiNetworkPolicy for localnet, UDN Services/Routes).
- [ ] Backup screenshots for Parts 1–5 (`images/demo6-*.webp`, placeholders in the deck).
- [ ] Set the presentation date on the title slide and "See you next time" on the Q&A slide.
- [ ] user2 (view) has no role yet. Maybe: user2 can't see NADs or the network-status of other projects.
