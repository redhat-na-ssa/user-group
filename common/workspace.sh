#!/usr/bin/env bash
# Build the presenter's terminal workspace for a demo, outside the repo:
#
#   ${DEMO_WORKSPACE_DIR}/<demo>/      (default ~/faa-demo/<demo>)
#     cheatsheet.sh + the demo's YAML files   copied from this working copy
#     <user>.kubeconfig                       one session per identity
#     <user>.rc                               start a terminal tab as that user
#
# Identities come from <demo>/demo.env: ADMIN_USER gets a copy of your current
# oc session (no password needed), EDIT_USER/VIEW_USER are logged in fresh.
# Run it shortly before presenting - user tokens expire (24h by default).
# Re-running refreshes everything; nothing in the workspace is precious.
#
#   common/workspace.sh demo1-fundamentals
#   bash --rcfile ~/faa-demo/demo1-fundamentals/user3.rc    # one per tab
source "$(dirname "$0")/lib.sh"

[[ $# -eq 1 ]] || die "usage: $0 <demo directory, e.g. demo1-fundamentals>"
DEMO=${1%/}
REPO="$(cd "${COMMON_DIR}/.." && pwd)"
DEMO_DIR="${REPO}/${DEMO}"
[[ -f "${DEMO_DIR}/demo.env" ]] || die "${DEMO_DIR}/demo.env not found"
source "${DEMO_DIR}/demo.env"
WS="${DEMO_WORKSPACE_DIR}/${DEMO}"

require_login admin
[[ "$(oc whoami)" == "${ADMIN_USER}" ]] \
  || warn "Logged in as $(oc whoami), not ${ADMIN_USER} - the ${ADMIN_USER} tab gets this session"

info "Workspace ${WS}"
mkdir -p "${WS}"
cp "${DEMO_DIR}/cheatsheet.sh" "${COMMON_DIR}/next.sh" "${WS}/"
rm -f "${WS}/.next-pos"   # F12 "next command" starts at the first one
# The same files the web terminal downloads: the deck's "files" list in the
# faa-demo playbook
"${REPO}/.venv/bin/python" - "${REPO}" "${DEMO}" <<'EOF' | while read -r f; do cp "${DEMO_DIR}/${f}" "${WS}/"; done
import sys, yaml
repo, demo = sys.argv[1:]
decks = yaml.safe_load(open(f"{repo}/faa-demo/playbook.yml"))[0]["vars"]["decks"]
print("\n".join(next(d for d in decks if d["name"] == demo).get("files", [])))
EOF
ok "Copied cheatsheet.sh, next.sh and the demo files"

info "Sessions"
oc config view --raw --minify > "${WS}/${ADMIN_USER}.kubeconfig"
chmod 600 "${WS}/${ADMIN_USER}.kubeconfig"
ok "${ADMIN_USER}: copy of the current session"
for u in "${EDIT_USER}" "${VIEW_USER}"; do
  DEMO_KUBECONFIG_DIR="${WS}" login_user "${u}"
done

# One terminal for every identity: a kubeconfig with a context per user, named
# after the user, all on the demo's project ("oc config use-context user3").
# F12 types that switch when the next cheat-sheet command is another user's.
ctx_tmp=$(mktemp -d)
for u in "${ADMIN_USER}" "${EDIT_USER}" "${VIEW_USER}"; do
  cp "${WS}/${u}.kubeconfig" "${ctx_tmp}/${u}"
  KUBECONFIG="${ctx_tmp}/${u}" oc config rename-context "$(KUBECONFIG="${ctx_tmp}/${u}" oc config current-context)" "${u}" >/dev/null
  KUBECONFIG="${ctx_tmp}/${u}" oc config set-context "${u}" --namespace="${NS}" >/dev/null
done
KUBECONFIG="${ctx_tmp}/${ADMIN_USER}:${ctx_tmp}/${EDIT_USER}:${ctx_tmp}/${VIEW_USER}" \
  oc config view --raw --flatten > "${WS}/demo.kubeconfig"
chmod 600 "${WS}/demo.kubeconfig"
rm -rf "${ctx_tmp}"
ok "demo: one kubeconfig, contexts ${ADMIN_USER} ${EDIT_USER} ${VIEW_USER} (starts as ${ADMIN_USER})"

for u in demo "${ADMIN_USER}" "${EDIT_USER}" "${VIEW_USER}"; do
  cat > "${WS}/${u}.rc" <<EOF
# Terminal for ${u} (written by common/workspace.sh; "demo" = every user, one terminal).
#   bash --rcfile ${WS}/${u}.rc
[ -f ~/.bashrc ] && . ~/.bashrc
export KUBECONFIG=${WS}/${u}.kubeconfig
cd ${WS}
. ./cheatsheet.sh
# F12 on an empty prompt: the next cheat-sheet command (shared by all tabs)
DEMO_USERS="${ADMIN_USER} ${EDIT_USER} ${VIEW_USER}" DEMO_ADMIN="${ADMIN_USER}" . ./next.sh
# Prompt: [command number] live 'oc whoami' (follows any oc login/logout or
# context switch), in the user's colour - bright ones, for a dark terminal:
# admin red, edit green, view yellow (anyone else magenta)
__demo_whoami() {
  __demo_user=\$(oc whoami --request-timeout=3s 2>/dev/null) || __demo_user='(not logged in)'
  case "\$__demo_user" in
    ${ADMIN_USER}) __demo_color='1;91' ;; ${EDIT_USER}) __demo_color='1;92' ;;
    ${VIEW_USER}) __demo_color='1;93' ;; *) __demo_color='1;95' ;;
  esac
}
# No dark blue on a dark background: jq (null:false:true:numbers:strings:
# arrays:objects:object keys) and ls (directories, links)
export JQ_COLORS='0;37:0;93:0;93:0;96:0;92:1;37:1;37:1;96'
export LS_COLORS="\${LS_COLORS:+\$LS_COLORS:}di=01;96:ln=01;95"
PROMPT_COMMAND="__demo_whoami\${PROMPT_COMMAND:+; \$PROMPT_COMMAND}"
PS1='\[\e[2m\][\#]\[\e[0m\] \[\e[\${__demo_color}m\]\${__demo_user}\[\e[0m\] \W \\$ '
EOF
  # The one-terminal session always starts as the admin (a context switch is
  # saved in the kubeconfig, so a new terminal would start as the last user)
  if [[ ${u} == demo ]]; then
    echo "oc config use-context ${ADMIN_USER} >/dev/null" >> "${WS}/demo.rc"
  fi
done
ok "Wrote demo.rc ${ADMIN_USER}.rc ${EDIT_USER}.rc ${VIEW_USER}.rc"

echo
info "One terminal for the whole demo (F12 switches users):"
echo "    bash --rcfile ${WS}/demo.rc"
info "Or one tab per user:"
for u in "${ADMIN_USER}" "${EDIT_USER}" "${VIEW_USER}"; do
  echo "    bash --rcfile ${WS}/${u}.rc"
done
echo "F12 on an empty prompt types the next cheat-sheet command (Enter runs it); 'next' shows where you are."
