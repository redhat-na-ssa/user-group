# shellcheck shell=bash
# "Next command" for the demo terminals: press F12 on an empty prompt and the
# next command from the cheat-sheet appears there, as if typed. It does not
# run: press Enter (or edit it first, or clear it with Ctrl-U). Typing your
# own commands works as always.
#
# The position moves on only when the command runs: clear it (Ctrl-U) or
# Ctrl-C instead, and the next F12 offers it again. Edited commands count.
#
# One terminal for every identity (demo.rc): its kubeconfig has a context per
# user, named after the user. When the next command belongs to another user,
# F12 first types "oc config use-context <user>" - Enter switches (the prompt
# shows who you are, in that user's colour), and the next F12 brings the
# command. In a single-user tab (<user>.rc) it says which tab to use instead.
# The position is kept in .next-pos in the workspace, shared by all shells.
# "next solo": no switching, every command as whoever you are (timing runs).
#
# Who runs a command, read from the cheat-sheet as it is:
#   - a part's header names its first user:  "# ---- 4 - ... (admin, then user3)"
#     "admin" means the demo's ADMIN_USER (DEMO_ADMIN), whatever its login is
#   - a comment starting with a user name hands over to that user from that
#     line on:                                "oc scale ...   # user3: only 7 start"
#   - "# laptop" runs in any tab (ab); comment-only lines are not commands.
# Trailing comments (two or more spaces, then #) are left off the command.
#
#   next          where we are, and the next few commands
#   next 4        jump to the start of part 4
#   next +  /  -  skip one / go back one
#   next 0        back to the start
#   next solo     ignore who a command is for; "next team" to switch again
# Key: F12 (NEXT_KEY to change, e.g. NEXT_KEY='\C-n').

[[ $- == *i* ]] || return 0

__NEXT_POSFILE="${PWD}/.next-pos"
__NEXT=()
mapfile -t __NEXT < <(awk -v users=" ${DEMO_USERS:-} " -v admin="${DEMO_ADMIN:-}" '
  function norm(u) { return (u == "admin" && admin != "") ? admin : u }
  function known(u) { return index(users, " " norm(u) " ") > 0 }
  /^# -----/ {
    part = $3; owner = ""
    if (match($0, /\(.*\)/)) {
      n = split(substr($0, RSTART + 1, RLENGTH - 2), w, /[^A-Za-z0-9_-]+/)
      for (i = 1; i <= n; i++) if (known(w[i])) { owner = norm(w[i]); break }
    }
    next
  }
  part == "" || /^[[:space:]]*#/ || NF == 0 { next }
  {
    cmd = $0; note = ""
    if (match(cmd, /[[:space:]][[:space:]]+#.*$/)) {
      note = substr(cmd, RSTART); cmd = substr(cmd, 1, RSTART - 1)
    }
    who = owner
    if (match(note, /#[[:space:]]*[A-Za-z0-9_-]+/)) {
      w1 = substr(note, RSTART, RLENGTH); sub(/^#[[:space:]]*/, "", w1)
      if (w1 == "laptop") who = "any"
      else if (known(w1) && substr(note, RSTART + RLENGTH, 1) == ":") { owner = norm(w1); who = owner }
    }
    printf "%s\t%s\t%s\n", part, who, cmd
  }' "${CHEATSHEET:-cheatsheet.sh}")

__next_pos() { local p; p=$(cat "$__NEXT_POSFILE" 2>/dev/null); echo "${p:-0}"; }
__next_last() { HISTTIMEFORMAT= history 1 | sed 's/^ *[0-9]* *//'; }

# When a command starts (PS0, before it runs - so a long one like ab or a
# -w watch has already moved the queue on): is it the one F12 filled in?
# The same text, or edited but with the same first three words.
__NEXT_PENDING=
__next_started() {
  [[ -n $__NEXT_PENDING ]] || return 0
  local ran want
  ran=$(__next_last); read -ra ran <<<"$ran"; read -ra want <<<"$__NEXT_CMD"
  [[ "${ran[*]:0:3}" == "${want[*]:0:3}" ]] && echo $(( __NEXT_PENDING + 1 )) > "$__NEXT_POSFILE"
  return 0
}
PS0='$(__next_started)'"${PS0:-}"
__next_clear() { __NEXT_PENDING=; }
PROMPT_COMMAND="__next_clear${PROMPT_COMMAND:+; $PROMPT_COMMAND}"
__NEXT_SOLO=
__NEXT_CONTEXTS=" $(oc config get-contexts -o name 2>/dev/null | tr '\n' ' ') "
__next_say() { printf '\e[2m[next: %s]\e[0m\n' "$*"; }

__next_key() {
  local i part owner cmd
  if [[ -n $READLINE_LINE ]]; then __next_say "clear the line first (Ctrl-U)"; return; fi
  i=$(__next_pos)
  if (( i >= ${#__NEXT[@]} )); then __next_say "end of the cheat-sheet"; return; fi
  IFS=$'\t' read -r part owner cmd <<<"${__NEXT[i]}"
  if [[ -z $__NEXT_SOLO && $owner != any && $owner != "${__demo_user:-}" ]]; then
    if [[ $__NEXT_CONTEXTS == *" $owner "* ]]; then
      READLINE_LINE="oc config use-context $owner"; READLINE_POINT=${#READLINE_LINE}
    else
      __next_say "part $part, for $owner - switch to the $owner tab"
    fi
    return
  fi
  READLINE_LINE=$cmd
  READLINE_POINT=${#cmd}
  __NEXT_CMD=$cmd
  __NEXT_PENDING=$i
}

next() {
  local i n j part owner cmd
  i=$(__next_pos); n=${#__NEXT[@]}
  case "${1:-}" in
    "") ;;
    +) i=$(( i < n ? i + 1 : n )) ;;
    -) i=$(( i > 0 ? i - 1 : 0 )) ;;
    0) i=0 ;;
    solo) __NEXT_SOLO=1; echo "next: solo - every command as you"; return 0 ;;
    team) __NEXT_SOLO=; echo "next: team - F12 switches users"; return 0 ;;
    *) for (( j = 0; j < n; j++ )); do
         [[ ${__NEXT[j]%%$'\t'*} == "$1" ]] && { i=$j; break; }
       done
       (( j == n )) && { echo "next: no part $1"; return 1; } ;;
  esac
  echo "$i" > "$__NEXT_POSFILE"
  for (( j = i; j < i + 4 && j < n; j++ )); do
    IFS=$'\t' read -r part owner cmd <<<"${__NEXT[j]}"
    printf '%s %-2s %-6s %s\n' "$([[ $j == "$i" ]] && echo '>' || echo ' ')" "$part" "$owner" "$cmd"
  done
  (( i >= n )) && echo "  (end of the cheat-sheet)"
  return 0
}

bind -x "\"${NEXT_KEY:-\\e[24~}\":__next_key"
