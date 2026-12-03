# Setting up demos on OpenShift

This project is to hold configurations for an OpenShift cluster (clusters once the ACM demo is done) which illustrate specific key features. There are going to be multiple demos, each of them need about 30-40 minutes of talk/demo only. The "slides" should be no more than 10 minutes of the whole process.

## Slide deck

A 5-10 minute slide deck using **reveal.js** needs to be created - this will be used for the introduction. (Not Marp: reveal.js supports vertical slides, which the screenshot backups below rely on, plus Markdown slides and speaker notes.) I'll supply branding logos and formatting to make it look official. Each area may use different products so product logos may change and not all just show OpenShift and Kubernetes. The `branding/` directory in the root holds the brand source material (logo packs, presentation template) and is internal only: it is never committed and never referenced by a presentation.

### Deck structure (every demo)

One reveal.js deck per demo, at `<demo>/slides/index.html`. The site root (`faa-demo/templates/index.html.j2`) is a page that lists the decks to pick from. Time budget: aim for 30 minutes for the whole session (slides + demo) - not much less, and never more than 40; slides take no more than 10 minutes of it. If a run-through comes in well under 30, add depth to the demo (or plan to use the optional down slides) rather than leave the time empty.

Horizontal flow (RIGHT arrow), about 5 slides before the demo starts:
1. **Title** - the demo's name, the presentation date, the Red Hat and FAA logos (no footer).
2. **Who are we** - one column per Red Hat presenter (photo once permission is given, name, title); under them the mission statement "Enable FAA to get more value out of Red Hat technologies".
3. **What we will cover today** - the demo's steps in plain, non-technical words (no Kubernetes terms; those are explained during the demo). It mirrors the wrap-up slide, which says the same in product terms.
4. **Concepts covered** - one overview slide (demo 1: "What is OpenShift?"). The detailed concept slides are vertical slides under it (DOWN arrow), used only when the audience needs them; RIGHT goes straight on to the demo.
5. **Demo steps** - an intro slide (the picture of what gets built), then one slide per demo step showing the steps taken and the commands ("The same, as code"), so it's easy to show later what was done. Console screenshots of the step go in vertical backup slides under it (see "Demo scripts").
6. A short wrap-up, then the **Q&A** slide (last): a "Q&A" banner, a link and QR code to the deck on GitHub Pages (https://redhat-na-ssa.github.io/user-group/<demo>/), "See you next time: <next demo>" once the next topic is set, and a few short discussion prompts (was it useful, is the format right, what next) - the session ends with a conversation, not just questions. The QR code is captioned "Presentation source". The follow-up app is **not** linked from any deck or public page (the decks are public on GitHub Pages; the audience's questions must not be) - the presenter opens it from a bookmark.

Every slide except title and Q&A shows the demo/workshop title in the footer and a page number. The page number only appears when the mouse hovers over it (bottom right): the total includes the backup slides, which the audience shouldn't count.

### Look and content

- Dark theme only, 16:9. The styling is defined once in `common/deck/theme.css` (modelled on the dark layouts of the Red Hat template) and `common/deck/deck.js`; use the existing classes (`title-slide`, `about`, `term`, `steps`, `backup`, `qa`, `diagram`, ...) rather than inline styles.
- Slides have few words, not a bunch of bullets. Use images and diagrams to illustrate the concepts used in the demo. Diagrams are inline SVG using the shared red line-art icons in `common/deck/icons.svg` (`<use href="#i-pod">`). Any new logo or image a slide needs is taken from the brand packs in `branding/` first: extract it into `<demo>/images/` and reference it there (see below).
- Every slide has speaker notes - a paragraph or two (`<aside class="notes">`). Lots of words in the notes are preferred to words on the slide. Demo-step notes include the exact CLI commands to type.

A presentation template has been placed in branding named "Red Hat standard presentation template.odp". It's a LibreOffice Impress template (as created by Google Slides) and it holds a lot of standards for slide layouts. Notice the wide format (16:9, not 4:3) and notice there are bright and dark templates. So the same type of example is there multiple times with different "color codes". For this, I want to use the dark themes, so the dark/black options are needed. You'll find zip files with all the logos and common graphics too.

Brand material is used internally only: `branding/` (anywhere in the repo) is excluded by `.gitignore`, and its zip files and .odp template are symlinks to my local brand folder. Whenever a deck needs a new logo or image, look in the brand packs first. For each demo, extract only the images its deck uses into `<demo>/images/` and have the presentation reference them there. Use the "Reverse" SVG variants (made for dark backgrounds), give them short names (e.g. `redhat-logo.svg`) and record each file's source pack and original name in `<demo>/images/SOURCES.md`. The FAA logo was supplied separately (`faa-seal.svg`, see demo 1's `SOURCES.md`). Upstream projects (Kubernetes, Tekton, Python, PostgreSQL, ...) are not in the Red Hat packs: for now use the official logo from the project's own website, stored in `<demo>/images/` with its source URL in `SOURCES.md`. Prefer SVG, and a variant that reads on a dark background. These may later be replaced with corporate-suggested versions.

## Presentation namespace (faa-demo)

Slides and demos run from the same cluster, in separate namespaces:
- `faa-demo` - the presentation: the static reveal.js slide decks (served by a web server) and the questions/follow-up application.
- `demo-intro`, ... - one namespace per demo, holding only what the demo needs.

A single Ansible playbook initializes `faa-demo` with the static slides and the follow-up app.

Follow-up app: a simple web app, opened by the presenter in a separate browser tab (private: never linked from a deck or the public GitHub Pages site), where parking-lot / follow-up points are typed in during the session and saved persistently for later. Its source lives in Gitea (like the demo apps) and it is built and deployed on the cluster.

## Key information

The values below describe my lab cluster; others will run this on theirs. Never hardcode a cluster hostname in a repo file. Scripts and playbooks read the API URL, console URL and apps domain from the logged-in cluster (`common/env.sh`, `common/vars.yml`) and derive everything else from them (Gitea is `local-gitea-gitea.<apps domain>`, the slides are `slides-faa-demo.<apps domain>`). Cheat-sheets compute `APPS` from `oc whoami --show-console`, which works for any user. Docs, notes and slides write `apps.<cluster-domain>`.

OpenShift:
  api: https://api.homeocp.ocp4.peterlarsen.org:6443
  console: https://console-openshift-console.apps.homeocp.ocp4.peterlarsen.org
Git: https://gitlab.peterlarsen.org (exists, but not trusted enough to be in the critical path of a demo)
  Demo source repos: Gitea on the cluster, installed just for demos.
    URL: https://local-gitea-gitea.apps.homeocp.ocp4.peterlarsen.org (service local-gitea:3000, namespace gitea; managed by the RHPDS Gitea operator)
    User: demo / welcome1 (member of org ocpdemo; ocpdemo is an org, not a login). No user1..user10 in Gitea. Demo repos live in the ocpdemo org. Settings are in common/env.sh.
    Import from Git and the pipelines use the public route URL (https://local-gitea-gitea.apps.../ocpdemo/<repo>.git). Two cluster settings make that work, both applied by faa-demo/playbook.yml: (1) git in task pods trusts the cluster CA bundle - OpenShift Pipelines mounts it at /tekton-custom-certs/ca-bundle.crt but only advertises it via SSL_CERT_DIR (a hashed-directory lookup git ignores), so `common/manifests/tektonconfig-git-ca.patch.yaml` sets GIT_SSL_CAINFO in the TektonConfig default pod template, cluster-wide; (2) a CORS header on the Gitea route, because the console checks the repo from the browser. The in-cluster Service URL (http://local-gitea.gitea.svc:3000/...) still works for clones, but the console then shows "The Gitea repository is unreachable". Gitea allows webhooks to cluster-internal addresses (ALLOWED_HOST_LIST = external,private).
  Console plugins: the OpenShift Virtualization plugin (kubevirt-plugin) is disabled on purpose - while enabled it takes over every Template page (list, details, Search) and shows only VM templates, hiding the demo's postgresql-demo template. verify.sh checks it (Administration -> Cluster Settings -> Configuration -> Console -> Console plugins).
  Note: the cluster has a leftover GitLab CRD but no GitLab operator or instance - it is not an option without reinstalling.
Container repo: quay2.peterlarsen.org

During development, the oc/kubectl command will be authenticated as a cluster admin. There are a set of non privileged users (user1-user10) with the password welcome1 that would be used to demonstrate developer and other non admin things.

## Repository layout

- `branding/` - internal brand source material (git-ignored, never referenced by a deck)
- `common/` - shared settings and helpers used by every demo: `vars.yml` (Ansible), `env.sh`/`lib.sh` (shell), `workspace.sh` (the presenter's terminal workspace, see "Execution environment"), `deck/` (reveal.js theme `theme.css`, bootstrap `deck.js` and diagram icons `icons.svg` shared by all decks)
- `faa-demo/` - the presentation namespace: `playbook.yml` (namespace, Gitea repos `ocpdemo/faa-slides` + `ocpdemo/faa-followups`, build pipeline, deployments), `slides-site/` (nginx + reveal.js/fonts image), `followup-app/` (Flask + SQLite), `preview.sh` (local preview of the decks at http://localhost:8000/, files symlinked from the working copy so edits show on refresh). Add each new demo's deck to the `decks` list in the playbook.
- Ansible runs from a project venv: `python3 -m venv .venv && .venv/bin/pip install -r requirements.txt`, then `ansible-galaxy collection install -r requirements.yml -p ./collections` (`.venv/` and `collections/` are git-ignored). Run from the repo root: `.venv/bin/ansible-playbook faa-demo/playbook.yml`. `ansible.cfg` is only read from the current directory, so each playbook directory also has a `collections -> ../collections` symlink (Ansible searches `collections/` next to the playbook): that lets the playbook run from its own directory too. Add the same symlink for every new playbook directory.
- `demoN-<name>/` - one directory per demo: setup/verify/reset/teardown automation, `DEMO-SCRIPT.md` (presenter talk track), the reveal.js deck (`slides/index.html`), `images/` (the logos extracted for this deck, diagrams and console screenshots; see `images/SOURCES.md`) and the terminal cheat-sheet (see "Demo scripts"). Automation must be idempotent.

Demo 1 was first built with shell scripts (`setup.sh`, `verify.sh`, `reset.sh`, `teardown.sh`, `steps/NN*-*.sh`); these are to be converted to Ansible.

## Demo scripts

To setup a cluster with the pre-reqs for the demo, and to set/reset a demo to a given state, we use Ansible (ansible-core) whenever possible. Avoid using shell scripts for this.

The demo is primarily GUI-driven, but a CLI must be available to showcase the same steps from the command line. In the speaker notes, show the CLI commands like "oc get pods", "oc new-app" to be run at each step to remind the speaker of exactly what to type. Have the same commands in a single cheat-sheet file per demo (`<demo>/cheatsheet.sh`), to quickly reference or copy/paste forgotten commands in the heat of the presentation.

**Execution environment.** The CLI runs in terminal windows on the presenter's laptop, not in the OpenShift web terminal (its files don't persist between sessions). The presenter has two monitors and screen-shares one of them (sessions are remote for now; later ones may be in person):
- **Shared screen:** a full-screen browser with two tabs, the deck and the OpenShift console (a private window when showing another user's view, e.g. user2), plus one terminal window with a tab per demo identity (admin, edit user, view user). The terminal is dragged onto the shared screen when the CLI is shown, so it must read well to the audience: a large font, and the prompt shows which user is typing.
- **Private screen:** speaker notes and a second terminal with the cheat-sheet, never shown.

`common/workspace.sh <demo>` builds this environment outside the repo, in `~/faa-demo/<demo>/` (`DEMO_WORKSPACE_DIR`): the cheat-sheet, the demo's YAML files (the deck's `files` list in the faa-demo playbook) and one kubeconfig plus one rc file per identity (`bash --rcfile ~/faa-demo/<demo>/user3.rc` opens a tab as user3, in that directory, with the `cheat` command loaded). The admin session is a copy of the current `oc` login; the demo users are logged in fresh, so run it shortly before presenting (tokens expire). It also writes `demo.rc`: **one terminal for every identity** (a kubeconfig with a context per user, named after the user; the prompt shows the user in its colour - bright ones for a dark terminal: admin red, edit green, view yellow; jq and ls colours avoid dark blue too). Every terminal loads `common/next.sh`: **F12 on an empty prompt types the next cheat-sheet command** (Enter runs it; Ctrl-U clears it and it's offered again); when the next command is another user's, F12 first types `oc config use-context <user>`. The position is shared by all terminals (`.next-pos` in the workspace) and moves when a command starts; `next` / `next N` / `next -` show or move it, `next solo` stops the switching (everything as you). It reads the cheat-sheet as is, so keep its format: a part header names its first user (`# ---- 4 - ... (admin, then user3)`; "admin" means the demo's `ADMIN_USER`), a hand-over line's comment starts with the new user (`# user3: ...`), `# laptop` marks a command for any tab, and comment-only lines are not commands. Nothing temporary goes into the repo. Every command in the notes and the cheat-sheet must work from that directory as the user the step names. The OpenShift web terminal remains a fallback (the cheat-sheet can still be downloaded there from the slides site), so keep the cheat-sheet and every other file opened in a terminal plain ASCII (no "·", "→", curly quotes): the web terminal has no UTF-8 locale and shows such characters as raw bytes like `<C2><B7>`.

When a demo uses the GUI, the main pages need a slide with a screen-dump, placed as a vertical slide (reached by pressing down, not right) under the step's slide, so it can be used as a backup if the demo system is having issues. They are mostly for people reading the deck after the session (the live demo is the primary path), so give each one a title and short captions that explain it without the speaker notes; two related screenshots can share a slide (`shot-pair` in theme.css). Screen-dumps are taken by hand while the demo script is developed, and stored in the demo's `images/` directory as **lossless WebP** (`demo1-<part>-<what>.webp`): pixel-identical to the PNG, about 70% smaller. Convert with `magick shot.png -strip -define webp:lossless=true -define webp:method=6 -quality 100 shot.webp` (lossy WebP or PNG8 come out larger or blurrier on console screenshots), check it with `magick compare -metric AE shot.png shot.webp null:` (0 = identical), keep files mode 644, and don't commit the PNG.

Console conventions for demos: use the **Developer perspective** for the demo users; describe navigation as a new user sees it (no pinned items - e.g. reach a Deployment's full page from Topology). Show a change once in the console, then apply it "as code" (a small YAML/patch file) to make the point that the console isn't the tool for real development. Point out console side effects when they appear (e.g. Instantiate Template leaves a `<template>-parameters-…` Secret with the form values). Longer term, the demos should steer the audience toward the CLI, Ansible or GitOps (Argo CD) as the way to do real work, with the console for learning and looking around.

## Demo 1 - OpenShift fundamentals

This introduces containers and pods, services, routes/ingress, deployments and how deployments can be refreshed or automatically updated. It will cover the console view of pods, how to interact with runtimes and understand what is going on. Core concepts like project RBAC and understanding namespaces is going to be a big part of the focus.

There should be at least two applications - a web frontend and a database. The focus isn't on the code but on how to manage them.

namespace/project: demo-intro
Admin user: "admin" in all slides, notes, docs and cheat-sheets - the demo identity with cluster-admin rights that sets up the demo. Its login is `ADMIN_USER` in each `demo.env` (peter on my lab cluster; others set their own), and only scripts and `demo.env` use the real login name.
Demo user: user3 - has edit rights to the project
Demo user: user2 - has view rights to the project

App: a guestbook (Python/Flask frontend + PostgreSQL). Every page shows the version, the serving pod and a banner colour (APP_COLOR), so new versions, load balancing and config changes are visible in the browser. A new version is a change to `VERSION` in app.py, committed in Gitea (ocpdemo/guestbook). PostgreSQL is deployed live from a project-local template (`postgresql-demo`, "PostgreSQL 15" in the Developer Catalog) - our own because the stock template and Helm chart create the deprecated DeploymentConfig; it creates a Deployment, Service, Secret `postgresql` (keys database-user/-password/-name) and PVC.

Structure of the session:
- Slides (<= 10 min): title, Who are we, What we will cover today, "What is OpenShift?" (the "OpenShift architecture 1:1" term slides - node, pod, container, deployment, service, route, project/namespace, etc. - are vertical slides under it, optional), then the demo intro "Live demo: today's application".
- Demo order: 1 deploy PostgreSQL from the catalog, 2 pods, 3 from source code (Import from Git + pipeline), 4 self-healing and scaling, 5 projects and RBAC (deliberately not first), 6 a commit becomes a new version (the EventListener is created live here, not in setup), 7 configuration and rollback.
- Demo: keep most of it in the OpenShift console, not the CLI. Prep work before the demo (automation) is fine and expected; the console-driven part is what the audience sees.

Builds: use OpenShift Pipelines (Tekton), not a bare S2I BuildConfig - pipelines show better in the console and look less cryptic to non-developers. This means the app source lives in a Git repo the pipeline clones from. The app is created live with the console's Import from Git (Pipelines build option) and **must be named `guestbook`**, because the pre-staged Gitea webhook -> EventListener -> TriggerTemplate starts the pipeline by that name.

## Demo 2 - OpenShift Admin - overview

Internal note - both storage and networking has been covered, including limits/quotas.  This would probably need to be a IDM configuration, covering how access and roles are managed, options etc.

Directory `demo2-admin/` (scaffold). Networking, storage and limits/quotas are not repeated: one recap slide links to the demo 6, 4 and 3 decks (relative links, `../demoN-<name>/`). The focus is identity and access - how a user's rights are changed per project and cluster-wide. Upgrades / mirror registry, operators and monitoring are concept slides only (one overview, details as DOWN slides) plus an optional look-only part.

- namespaces: `demo-admin` (the team app `webapp`; only the admin has access at the start) and `demo-idm` (the directory, plus a suspended group-sync CronJob run by hand in the demo).
- The directory, for now: an in-cluster stand-in in `demo-idm` (389 Directory Server, the LDAP server inside IdM) - easy to reset, no risk to lab infrastructure. It is laid out like IdM (`cn=users,cn=accounts`, `cn=groups,cn=accounts`), OpenShift binds as a system account (`uid=ocp-bind,cn=sysaccounts,cn=etc`), and it has a lockout password policy (the "IdM policies are enforced" point). Directory settings (URL, suffix, bind DN, group filter) are in `demo.env`, so moving to the lab IPA later is mostly configuration - see demo2-admin/DEMO-SCRIPT.md, "Moving to a real IdM". Never put IPA server names in a deck.
- Identities: admin (htpasswd, `ADMIN_USER`); `dev1` (EDIT_USER) and `ops1` (VIEW_USER) are **directory** users who log in through the LDAP provider `demo-directory` - all their access comes from directory groups `team-dev` / `team-ops`, never from per-user bindings. dev2 is in the directory but never logs in.
- Hands off the cluster's logins: setup ADDS the `demo-directory` provider to `oauth/cluster` and writes the other providers back unchanged; teardown removes only it; `reset.yml` leaves it in place (each change rolls the OAuth server). Self-provisioning is shown, never changed. Details in demo2-admin/DEMO-SCRIPT.md.
- Demo order: 1 identity providers, 2 the directory's password policy (lockout), 3 group sync, 4 project access by group, 5 custom role (pod-restarter), 6 cluster-reader (ClusterRoleBinding), 7 service account + SCC anyuid, 8 dev1 changes teams in the directory -> rights follow, 9 optional: updates, operators, monitoring (look only).

Key areas this talk will cover

* OpenShift Networking
* OpenShift Storage
* Limits/Quotas (if time permits, optimizing limits using cost manager and other solutions)
* ClusterRoleBindings, ClusterRoles
* Service Accounts, SCC and privileged containers
* System Upgrade - Cluster Operator Updates and "standard" operator workloads.
  * How to maintain an internal registry with the container images needed to run/upgrade clusters instead of having each cluster download from *.redhat.com. 
* Authentication/Authorization
* Installing/managing operators
* Monitoring/observability

There's a local network IPA server infrastructure for this lab. There is a lab run set of IPA servers. A group on this system, setup a few demo users belonging to that group and be able to show the integration meaning user policies from the IDM (password policies for instance) can be enforced and control access to OCP.  There are 3 servers right now ipa1, ipa3 and ipa4 all in .peterlarsen.org (all the server names should be configurable and avoid hardcoding the values in the deck). We'll need to find a way to setup a service account or other way for the IDM feature to reach the servers for the purpose authentication of users.
NOTE - for this demo, the current implementation is to use a local ocp based idm server. The connection to the lab network IPA is postponed to later.

## Demo 3 - Resource Management in OpenShift

This section focuses on mapping resource management (cpu/gpu, memory, storage) from traditional OS management to Openshift. While most of OpenShift's resource management comes directly from upstream kubernetes, we'll use "Openshift" as the name in the demo. 

Key areas:
* Limits vs. Requests
* Quotas and project level limits
* Overcommit - memory vs CPU
* View consumption vs. reserved (prometheus/embedded dashboards)
* Storage usage (summary, refer to the storage overview for "details")
  * Key repeat: How to see how much "free" space there is
* Tools to "right size" resource use (Cost Management, HPA, VPA)
  * Key point - do not focus on a single large pod, but use auto-scaling for dynamic allocation.
* Memory and CPU allocation for OpenShift Virtualization
* Bonus: New project defaults

## Demo 4 - OpenShift Storage

Based on feedback, this will be one of many OPS specific presentations.  This demo will function to lay a foundation for how persistent storage is provided, maintained and used on OpenShift. 

ODF is already installed on the demo cluster and shared: the demo and its automation make NO changes to the cluster-wide ODF configuration (StorageCluster, StorageClasses incl. the default class, VolumeSnapshotClasses, pools, NooBaa, anything in openshift-storage). They only list the existing ODF storage classes (by provisioner) and consume them with namespaced objects - PVCs, VolumeSnapshots, ObjectBucketClaims - in the demo's own namespaces. Details in demo4-storage/DEMO-SCRIPT.md ("Hands off ODF").

Content:
* What is persistent storage in a k8s/ocp world
  * Emphemeral storage is the default
  * PV/PVC
  * Object Storage (relevant?)
  * RWX vs. RWO
  * Why local-storage should be avoided
* CSI - how the Container Storage Interface works
* Openshift Data Foundation demo
* Snapshots
* Backups and restore with OADP
* Basic diagnostics

## Demo 5 - External Key/Secret Management

This will be a demo using Hashicorp Vault to manage secrets in one or two namespaces with deployments that use these secrets, like TLS certificates, database connection information etc. 

Demo should show how management policies will be different depending on the environment type (dev, test, prod). It needs to show that each deployment, gets different values depending on the environment being used.

Directory `demo5-secrets/`. Premise: the customer already has an external secret manager; Vault stands in for it, and the OpenShift side is provider-agnostic (the same with CyberArk, AWS Secrets Manager, Azure Key Vault). Everything is shown in a GUI - the Vault web UI and the OpenShift console - with Ansible doing only setup/reset/teardown.

- Components: the Vault server is **installed before the session** (no waiting on installs during the talk) from HashiCorp's Helm chart via a `ProjectHelmChartRepository` in `demo-vault` (UI + Route on, Agent injector off - no cluster-wide webhook), initialized and unsealed by Ansible. Vault Config Operator (installed; it configures Vault, it does not run it) sets up policies, the Kubernetes auth method and the database/PKI engines as YAML. External Secrets Operator (Red Hat, installed) delivers secrets into each namespace; cert-manager (installed) issues certificates from Vault's PKI. Stakater Reloader is demo-only: installed by setup from its Helm chart into the one namespace that shows the env-var example, watching only that namespace (Role, no ClusterRole), removed by teardown.
- The External Secrets operator on the lab cluster was installed without an `ExternalSecretsConfig`, so its controller didn't run: setup creates `ExternalSecretsConfig/cluster` only if missing and marks it (annotation `demo5-secrets/created-by-demo`); teardown removes it only when marked.
- namespaces: `demo-vault` (Vault, the shared PostgreSQL, the guestbook image), `demo-secrets-dev`, `demo-secrets-test`, `demo-secrets-prod` (one guestbook each). user3: edit in dev, view in test, nothing in prod (Vault: userpass, dev's values only); user2: view in dev.
- App: the demo 1 guestbook, copied to Gitea `ocpdemo/guestbook-secrets` (demo 1 stays untouched). The page also shows the environment, the DB user it logged in as and the TLS certificate's expiry, so every rotation is visible in the browser. It reads the DB password from a mounted file (picked up without a restart); one value stays an env var to show the Reloader restart.
- Environments differ in policy, not just values: dev - developers can write their own path, short refresh; prod - only admin writes, shorter credential TTLs. Each namespace's service account may read only its own path (`guestbook/<env>`); dev reading prod is denied.
- Cleanup must leave nothing: only namespaced `SecretStore`/`Issuer` (no `ClusterSecretStore`/`ClusterIssuer`). Teardown order: Vault Config Operator objects first (their finalizers call Vault - delete Vault first and the namespace hangs in Terminating), then `helm uninstall` Vault and Reloader, then the namespaces (Vault's PVC goes with them), then a check that fails if any demo-labelled cluster-scoped object or namespace remains.
- Slides: "Secret or ConfigMap?" (rule: if a leak forces a change of the value, it's a Secret; DOWN: base64 is not encryption, who can read Secrets, etcd encryption, no Secrets in Git); "Your secret manager and OpenShift" (DOWN: how Vault works - seal, auth, policies, engines; ways into a pod - External Secrets vs Agent sidecar vs CSI; **backup: installing Vault on OpenShift** - chart, key values, init/unseal, operators; licensing - Vault is BSL, OpenBao is the open-source fork); before the agenda "the why": a real breach (Uber 2022, "as publicly reported") and a provocative line, with six "never do this" cards as DOWN slides ("Which of these have you seen?", also the first Q&A prompt).
- Demo order (~22 min): 1 the old-fashioned way (`oc create secret`, decode it, YAML in Git, rotate by hand - 2 min), 2 tour of the secret manager (Vault UI, its Helm release in the console - 2), 3 connect OpenShift to Vault as code (Vault Config Operator objects, a SecretStore per environment - 4), 4 same app, different values per environment, dev denied prod (4), 5 rotating a static secret (mounted file vs env var + Reloader - 3), 6 dynamic database credentials (short-lived PostgreSQL users per environment - 4), 7 TLS (Vault PKI + cert-manager, Route `externalCertificate`, short-lived cert renews on its own - 3).

## Demo 6 - OpenShift Networking for containers and virtual machines

Purpose - explain the CNI implementation on OpenShift, include Multus, NAD, CUDN and UDNs. The presentation must rely on graphical representation of concepts - and I suspect ascii art will not really do well here.

Show core k8s features focused on service vs pod network, service definition options (nodeport etc) and a high level description of the networking layers implemented on the nodes handles pod to service to pod traffic within the same node and across nodes. Discuss egress IP routing, including the IP address pool.

Discuss NetworkPolicy objects and how to implement a "no access by default" multi-tenant system, include the internal end points that should not be blocked, and how to open access between pod->service and between two namespaces.

Assume the audience know basic IPv4 networking but still quickly cover core features of DHCP, DNS, VLAN and other core features.  IPv6 won't be a central item here, do add it if a feature is IPv4 only.

Have one or two slides specifically for OpenShift Virtualization, primary pod network vs. UDN/NAD secondary. 

| CNI Plugin      | Primary Use Case             | Performance | Mobility & Hardware Constraints               | Evaluation Notes                                                                                 |
| :-------------- | :--------------------------- | :---------- | :-------------------------------------------- | :----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Bridge**      | Local host communication     | Moderate    | High mobility; SDN-managed.                   | Gold standard when combined with NMState Operator  |
| **Bond**        | Redundancy / Aggregation     | Moderate    | Moderate mobility; host config required.  |                                      
| **host-device** | Raw hardware access          | Maximum     | **No migration.** Bound to specific host NIC. | By passess OCP-Ingress |
| **ipvlan**      | High-density L3              | High        | High mobility; shares host MAC.               | All workloads share the host mac address \- mac address filtering, DHCP, vm integration issues should be considered **Use Case:** |
| **VLAN**        | L2 Traffic Isolation         | Moderate    | High mobility; VLAN-aware switch required.    | Poor fit for virtualization due to [Limitation](https://docs.redhat.com/en/documentation/openshift_container_platform/4.20/html/multiple_networks/secondary-networks#nw-multus-vlan-object_configuring-additional-network-cni)  unique NAD/vLAN per container per node.**Solution:**  Use NMState and linux Bridge instead **Use case:** Isolated, single-instance containers where 1 per host/vlan is a feature not a limitation. |
| **macvlan**     | Unique MAC identity          | High        | High mobility; potential switch MAC limits.   |                                                                        |
| **TAP**         | User-space packet processing | Moderate    | High mobility; application-dependent.         |                      |

## Demo 10 - OpenShift installation

Covers managed installation on:
* Cloud (AWS or Azure)
* Baremetal - remember to cover MetalLB and external features needed to make it successful
* Discuss key features of the install: Cluster Network, Machine Network, Service Network
* Bonus if time: Installing/configuring OpenShift Virtualization (Hyperconverged)

Covers the install-config.yaml for a typical install, and how the assisted installer works (in online mode).

The demo would not show a full install from scratch, but use pre-run configuration setups and show a video of the cluster being installed, and allow the demo person to connect to the "already created" cluster for followup. 

Potential Followup: Offline/disconnected installations


## more to come

(more to come)
