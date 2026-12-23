#!/usr/bin/env bash
# work-board.sh: the work board of one repo on one machine. One claim per piece of work says which session holds
# which paths, so another session sees it before it changes the same files. Registry only: it changes no git state.
# The board is the folder <git common dir>/arnfar-work. Every worktree of the repo shares it, git never commits it.
#   claim   <repo> <id> [--title <t>] [--session <name>] [--session-id <sid>] [--branch <b>] [--worktree <dir>]
#           [--base <branch>] [--overlap-ok] [<path>...]
#                                   write or update a claim. An update keeps started, the notes and every field
#                                   that is not given; paths given replace the paths. The paths given are tested
#                                   against the other active claims: an overlap writes nothing and exits 5 after
#                                   the OVERLAP lines, unless --overlap-ok. With no option and no path it only
#                                   marks the claim as alive; a claim that was stale gets the paths it keeps
#                                   tested again like new ones (exit 5 when another active claim holds them
#                                   now). session_id is CLAUDE_CODE_SESSION_ID when it is set.
#   list    <repo> [--brief]        one line per claim, then its paths, two spaces before each, unless --brief:
#                                   CLAIM <id> state=active|stale session=<name|-> branch=<b|-> worktree=<dir|->
#                                   base=<b|-> age=<h>h<m>m paths=<n> notes=<unread> | <title|->
#   overlap <repo> [--except <id>] <path>...
#                                   OVERLAP <id> session=<name|-> branch=<b|->: <your path> ~ <their path>
#                                   per hit with an active claim (exit 5), STALE-OVERLAP ... for a stale one.
#   note    <repo> <id> <text|->    add a note to that claim ("-" reads the text from stdin), stored byte for byte
#   notes   <repo> [<id>] [--session-id <sid>] [--take]
#                                   print the unread notes: NOTE <id> <time>: <text>. --session-id takes the
#                                   claims of that session, --take moves what it printed to <id>.notes/read/.
#   release <repo> <id>             remove the claim and its notes
#   prune   <repo>                  remove the stale claims, one PRUNED <id> line each
# A path is relative to the root of the repo; a folder ends with "/". Two paths overlap when they are equal or one
# is a folder that holds the other (a folder written without its "/" counts as a folder). "./", "//", "/./" and a
# "/." at the end are read away. In a repo whose disk does not tell upper from lower case (core.ignorecase is
# true) paths that differ only in case overlap too.
# A claim is stale when its worktree is set and that folder is gone, or its branch is set and there is no such
# local branch, or its file was not written for WORK_BOARD_STALE_HOURS hours (default 24). A stale claim never
# blocks and is removed only by release or prune.
# It never runs a git command that writes, never reads the network and never removes a claim that is not stale
# unless release names it. It reads the repo its repo argument names: GIT_DIR and the other git variables of the
# environment (set inside a git hook) are dropped first.
# Exit: 0 ok (also: no board yet), 1 refused or not a git repo, 2 usage, 5 overlap with an active claim.
# work-tree.sh reads this file for its functions; the commands below run only when it is started by itself.
die() { echo "work-board: $1" >&2; exit "${2:-1}"; }
# Inside a git hook, or in a shell that exports them, these name another repo than the repo argument.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_PREFIX GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_NAMESPACE

top=""; common=""; board=""; lock=""; locked=0; tmp=""; now=0; stale_hours=24; hits=0; np=""; n_unread=0; mt=""; stat_kind=""
branches=""; old_claims=""
c_title=""; c_session=""; c_sid=""; c_branch=""; c_tree=""; c_base=""; c_started=""; c_state=""; c_paths=()

valid_id() { [[ "$1" =~ ^[a-z0-9][a-z0-9-]*$ ]] && [ "${#1}" -le 60 ]; }
check_id() { # <id>
  valid_id "$1" ||
    die "an id is lower case letters, digits and dashes, at most 60 characters, got '$1'" 2
}

board_open() { # <repo>: sets top (the checkout the repo argument is in), common, board, lock, now and stale_hours
  local c out
  [ -n "$1" ] || die "no repo given" 2
  out="$(git -C "$1" rev-parse --show-toplevel --git-common-dir 2>/dev/null)" || die "not a git repository: $1"
  top="${out%%$'\n'*}"; c="${out#*$'\n'}"
  { [ -n "$top" ] && [ -n "$c" ] && [ "$c" != "$out" ]; } || die "not a git repository: $1"
  # git prints the common dir as it is seen from the folder it ran in; --path-format would need git 2.31
  case "$c" in /*) ;; *) if [ -d "$1/$c" ]; then c="$1/$c"; else c="$top/$c"; fi ;; esac
  common="$(cd "$c" 2>/dev/null && pwd -P)" && [ -n "$common" ] || die "cannot read the git folder of $1"
  board="$common/arnfar-work"; lock="$board/.lock"
  now="${EPOCHSECONDS:-}"; case "$now" in ''|*[!0-9]*) now="$(date +%s)" ;; esac
  stale_hours="${WORK_BOARD_STALE_HOURS:-24}"; case "$stale_hours" in ''|*[!0-9]*) stale_hours=24 ;; esac
  stale_hours=$((10#$stale_hours))
}

mtime_of() { # <path>: sets mt to the time it was last written in epoch seconds, or to nothing (GNU stat, then BSD stat)
  mt=""
  case "$stat_kind" in
    gnu) mt="$(stat -c %Y "$1" 2>/dev/null)" ;;
    bsd) mt="$(stat -f %m "$1" 2>/dev/null)" ;;
    *) if mt="$(stat -c %Y "$1" 2>/dev/null)"; then stat_kind=gnu
       elif mt="$(stat -f %m "$1" 2>/dev/null)"; then stat_kind=bsd
       fi ;;
  esac
  case "$mt" in ''|*[!0-9]*) mt="" ;; esac
}

old_lock() { # <folder>: true when it was made 60 seconds ago or more
  mtime_of "$1"
  [ -n "$mt" ] && [ $(( $(date +%s) - mt )) -ge 60 ]
}

lock_take() { # waits for the lock of the board; the lock of a holder that crashed is broken after 60 seconds
  local n=0
  mkdir -p "$board" 2>/dev/null || die "cannot create $board"
  while ! mkdir "$lock" 2>/dev/null; do
    if old_lock "$lock"; then
      # one waiter at a time breaks it, and looks again first: the lock may be a new one by now
      if mkdir "$lock.break" 2>/dev/null; then
        old_lock "$lock" && rmdir "$lock" 2>/dev/null
        rmdir "$lock.break" 2>/dev/null
      elif old_lock "$lock.break"; then rmdir "$lock.break" 2>/dev/null
      fi
    fi
    n=$((n + 1)); [ "$n" -le 700 ] || die "the board stays locked: $lock"
    sleep 0.1
  done
  locked=1
}
lock_drop() { [ "$locked" = 1 ] && rmdir "$lock" 2>/dev/null; locked=0; }
at_exit() { lock_drop; [ -z "$tmp" ] || rm -f "$tmp"; }
trap at_exit EXIT; trap 'exit 129' HUP; trap 'exit 130' INT; trap 'exit 143' TERM

claim_read() { # <claim file>: sets c_title c_session c_sid c_branch c_tree c_base c_started and the array c_paths
  local l
  c_title=""; c_session=""; c_sid=""; c_branch=""; c_tree=""; c_base=""; c_started=""; c_paths=()
  while IFS= read -r l || [ -n "$l" ]; do
    case "$l" in
      title=*) c_title="${l#title=}" ;;
      session_id=*) c_sid="${l#session_id=}" ;;
      session=*) c_session="${l#session=}" ;;
      branch=*) c_branch="${l#branch=}" ;;
      worktree=*) c_tree="${l#worktree=}" ;;
      base=*) c_base="${l#base=}" ;;
      started=*) c_started="${l#started=}" ;;
      path=*) c_paths[${#c_paths[@]}]="${l#path=}" ;;
    esac
  done < "$1"
}

claim_state() { # <claim file>, after claim_read: sets c_state to active or stale
  # The local branches and the claim files that are too old are read once for all claims, when first needed.
  c_state=stale
  if [ -n "$c_tree" ] && [ ! -d "$c_tree" ]; then return 0; fi
  if [ -n "$c_branch" ]; then
    [ -n "$branches" ] || branches=$'\n'"$(git -C "$top" for-each-ref --format='%(refname)' refs/heads 2>/dev/null)"$'\n'
    case "$branches" in *$'\n'"refs/heads/$c_branch"$'\n'*) ;; *) return 0 ;; esac
  fi
  [ "$stale_hours" != 0 ] || return 0
  [ -n "$old_claims" ] || old_claims=$'\n'"$(find "$board" -maxdepth 1 -name '*.claim' -mmin "+$((stale_hours * 60))" 2>/dev/null)"$'\n'
  case "$old_claims" in *$'\n'"$1"$'\n'*) return 0 ;; esac
  c_state=active
}

norm_path() { # <path>: sets np to the path as the board stores it; refuses a path that is not inside the repo
  np="$1"
  case "$np" in "$top"/*) np="${np#"$top"/}" ;; esac
  while :; do
    case "$np" in
      ./*) np="${np#./}" ;;
      *//*) np="${np%%//*}/${np#*//}" ;;
      */./*) np="${np%%/./*}/${np#*/./}" ;;
      */.) np="${np%/.}/" ;;
      *) break ;;
    esac
  done
  case "$np" in *$'\n'*|*$'\r'*) die "a path cannot hold a line break" 2 ;; esac
  case "$np" in ''|.|..|/*|../*|*/../*|*/..) die "a path is relative to the root of the repo and stays inside it, got '$1'" 2 ;; esac
}

one_line() { # <text>: prints it with every line break turned into a space
  local v="$1"
  v="${v//$'\r'/ }"; v="${v//$'\n'/ }"
  printf '%s' "$v"
}

overlap_scan() { # <id to leave out> <path>...: prints the OVERLAP and STALE-OVERLAP lines, sets hits (active only)
  # Two paths overlap when they are equal or one is a folder that holds the other. One awk run tests every pair,
  # so hundreds of paths against hundreds take well under a second and the lock is never held long. In a repo
  # whose disk does not tell upper from lower case (core.ignorecase) the paths are compared without case.
  local except="$1" f id p out ic=0
  shift; hits=0
  [ $# -gt 0 ] || return 0
  [ "$(git -C "$top" config --bool core.ignorecase 2>/dev/null)" = true ] && ic=1
  out="$(
    {
      for p in "$@"; do printf 'M%s\n' "$p"; done
      for f in "$board"/*.claim; do
        [ -f "$f" ] || continue
        id="${f##*/}"; id="${id%.claim}"
        [ "$id" = "$except" ] && continue
        claim_read "$f"; claim_state "$f"
        [ "${#c_paths[@]}" -gt 0 ] || continue
        printf 'I%s\nK%s\nS%s\nB%s\n' "$id" "$c_state" "${c_session:--}" "${c_branch:--}"
        for p in "${c_paths[@]}"; do printf 'P%s\n' "$p"; done
      done
    } | awk -v ic="$ic" '
      function key(s) { sub(/\/$/, "", s); return ic ? tolower(s) : s }
      function flush(   i, j, kind) {
        if (id != "") for (i = 1; i <= nm; i++) for (j = 1; j <= np; j++) {
          if (mk[i] == pk[j] || index(pk[j], md[i]) == 1 || index(mk[i], pd[j]) == 1) {
            if (state == "active") { kind = "OVERLAP"; hits++ } else kind = "STALE-OVERLAP"
            printf "%s %s session=%s branch=%s: %s ~ %s\n", kind, id, session, branch, mine[i], path[j]
          }
        }
        np = 0
      }
      { t = substr($0, 1, 1); v = substr($0, 2) }
      t == "M" { mine[++nm] = v; mk[nm] = key(v); md[nm] = mk[nm] "/"; next }
      t == "I" { flush(); id = v; next }
      t == "K" { state = v; next }
      t == "S" { session = v; next }
      t == "B" { branch = v; next }
      t == "P" { path[++np] = v; pk[np] = key(v); pd[np] = pk[np] "/" }
      END { flush(); print "#" hits + 0 }'
  )"
  # the last line is "#<number of hits>": without it awk did not run, and an overlap test that did not run is no pass
  hits="${out##*#}"
  case "$hits" in ''|*[!0-9]*) hits=0; die "cannot test the paths for an overlap (awk gave no answer)" ;; esac
  case "$out" in "#$hits"|*$'\n'"#$hits") ;; *) hits=0; die "cannot test the paths for an overlap (awk gave no answer)" ;; esac
  out="${out%"#$hits"}"
  [ -z "$out" ] || printf '%s' "$out"
}

unread_of() { # <id>: sets n_unread
  local x
  n_unread=0
  for x in "$board/$1.notes"/*; do [ -f "$x" ] && n_unread=$((n_unread + 1)); done
  return 0
}

fmt_time() { # <epoch seconds>: prints local time as 2026-01-31T09:05:00 (GNU date, then BSD date)
  local t
  case "$1" in ''|*[!0-9]*) printf '%s' "-"; return 0 ;; esac
  t="$(date -d "@$1" '+%Y-%m-%dT%H:%M:%S' 2>/dev/null)" || t="$(date -r "$1" '+%Y-%m-%dT%H:%M:%S' 2>/dev/null)" || t="$1"
  printf '%s' "$t"
}

# Read as a library (work-tree.sh): the functions above are all it needs.
[ "${BASH_SOURCE[0]}" = "$0" ] || return 0

usage() {
  echo "usage: work-board.sh claim <repo> <id> [--title <t>] [--session <name>] [--session-id <sid>] [--branch <b>] [--worktree <dir>] [--base <branch>] [--overlap-ok] [<path>...]" >&2
  echo "       work-board.sh list <repo> [--brief] | overlap <repo> [--except <id>] <path>... | note <repo> <id> <text|->" >&2
  echo "       work-board.sh notes <repo> [<id>] [--session-id <sid>] [--take] | release <repo> <id> | prune <repo>" >&2
  exit 2
}

cmd="${1:-}"; repo="${2:-}"
case "$cmd" in claim|list|overlap|note|notes|release|prune) ;; *) usage ;; esac
[ -n "$repo" ] || usage
shift 2
board_open "$repo"

case "$cmd" in
claim)
  id="${1:-}"; [ -n "$id" ] || usage
  check_id "$id"; shift
  title=""; session=""; sid=""; branch=""; tree=""; base=""; ok=0; paths=()
  has_title=0; has_session=0; has_sid=0; has_branch=0; has_tree=0; has_base=0; only_paths=0
  while [ $# -gt 0 ]; do
    if [ "$only_paths" = 0 ]; then
      case "$1" in
        --title) [ $# -ge 2 ] || usage; title="$(one_line "$2")"; has_title=1; shift 2; continue ;;
        --session) [ $# -ge 2 ] || usage; session="$(one_line "$2")"; has_session=1; shift 2; continue ;;
        --session-id) [ $# -ge 2 ] || usage; sid="$(one_line "$2")"; has_sid=1; shift 2; continue ;;
        --branch) [ $# -ge 2 ] || usage; branch="$(one_line "$2")"; has_branch=1; shift 2; continue ;;
        --worktree) [ $# -ge 2 ] || usage; tree="$(one_line "$2")"; has_tree=1; shift 2; continue ;;
        --base) [ $# -ge 2 ] || usage; base="$(one_line "$2")"; has_base=1; shift 2; continue ;;
        --overlap-ok) ok=1; shift; continue ;;
        --) only_paths=1; shift; continue ;;
        --*) die "unknown option for claim: $1" 2 ;;
      esac
    fi
    norm_path "$1"; paths[${#paths[@]}]="$np"; shift
  done
  if [ "$has_tree" = 1 ] && [ -n "$tree" ]; then
    case "$tree" in /*) ;; *) tree="$PWD/$tree" ;; esac
    [ -d "$tree" ] && tree="$(cd "$tree" && pwd -P)"
  fi
  lock_take
  f="$board/$id.claim"; started="$now"; back=0
  if [ -f "$f" ]; then
    claim_read "$f"; claim_state "$f"; was="$c_state"
    [ "$has_title" = 1 ] || title="$c_title"
    [ "$has_session" = 1 ] || session="$c_session"
    [ "$has_sid" = 1 ] || sid="$c_sid"
    [ "$has_branch" = 1 ] || branch="$c_branch"
    [ "$has_tree" = 1 ] || tree="$c_tree"
    [ "$has_base" = 1 ] || base="$c_base"
    case "$c_started" in ''|*[!0-9]*) ;; *) started="$c_started" ;; esac
    if [ "${#paths[@]}" = 0 ]; then
      paths=("${c_paths[@]}")
      # A stale claim blocked nobody, so another session may hold these paths by now: a claim that comes back
      # has the paths it keeps tested like new ones.
      if [ "$was" = stale ] && [ "${#paths[@]}" -gt 0 ]; then back=1; overlap_scan "$id" "${paths[@]}"; fi
    else overlap_scan "$id" "${paths[@]}"; fi
  elif [ "${#paths[@]}" -gt 0 ]; then
    overlap_scan "$id" "${paths[@]}"
  fi
  [ -n "$sid" ] || [ "$has_sid" = 1 ] || sid="$(one_line "${CLAUDE_CODE_SESSION_ID:-}")"
  if [ "$hits" -gt 0 ] && [ "$ok" = 0 ] && [ "$back" = 1 ]; then
    die "'$id' went stale and stays stale: $hits overlap(s) of its paths with a claim that is active now. Send the work to that session, wait, or claim again with --overlap-ok" 5
  fi
  if [ "$hits" -gt 0 ] && [ "$ok" = 0 ]; then
    die "'$id' is not claimed: $hits overlap(s) with an active claim. Send the work to that session, wait, or claim with --overlap-ok" 5
  fi
  tmp="$board/.$id.claim.$$"
  {
    printf 'id=%s\ntitle=%s\nsession=%s\nsession_id=%s\nbranch=%s\nworktree=%s\nbase=%s\nstarted=%s\n' \
      "$id" "$title" "$session" "$sid" "$branch" "$tree" "$base" "$started"
    for p in "${paths[@]}"; do printf 'path=%s\n' "$p"; done
  } > "$tmp" || die "cannot write $tmp"
  mv -f "$tmp" "$f" || die "cannot write $f"
  tmp=""
  lock_drop
  echo "claimed $id: ${#paths[@]} paths"
  ;;

list)
  brief=0
  case "${1:-}" in --brief) brief=1; shift ;; esac
  [ $# = 0 ] || usage
  [ -d "$board" ] || exit 0
  for f in "$board"/*.claim; do
    [ -f "$f" ] || continue
    id="${f##*/}"; id="${id%.claim}"
    claim_read "$f"; claim_state "$f"; unread_of "$id"
    case "$c_started" in ''|*[!0-9]*) age=0 ;; *) age=$((now - c_started)) ;; esac
    [ "$age" -ge 0 ] || age=0
    printf 'CLAIM %s state=%s session=%s branch=%s worktree=%s base=%s age=%dh%dm paths=%d notes=%d | %s\n' \
      "$id" "$c_state" "${c_session:--}" "${c_branch:--}" "${c_tree:--}" "${c_base:--}" \
      $((age / 3600)) $((age % 3600 / 60)) "${#c_paths[@]}" "$n_unread" "${c_title:--}" 2>/dev/null || exit 0   # the reader closed the pipe
    [ "$brief" = 1 ] && continue
    for p in "${c_paths[@]}"; do printf '  %s\n' "$p"; done
  done
  ;;

overlap)
  except=""; paths=(); only_paths=0
  while [ $# -gt 0 ]; do
    if [ "$only_paths" = 0 ]; then
      case "$1" in
        --except) [ $# -ge 2 ] || usage; except="$2"; shift 2; continue ;;
        --) only_paths=1; shift; continue ;;
        --*) die "unknown option for overlap: $1" 2 ;;
      esac
    fi
    norm_path "$1"; paths[${#paths[@]}]="$np"; shift
  done
  [ "${#paths[@]}" -gt 0 ] || usage
  [ -d "$board" ] || exit 0
  overlap_scan "$except" "${paths[@]}"
  [ "$hits" = 0 ] || exit 5
  ;;

note)
  [ $# = 2 ] || usage
  id="$1"; check_id "$id"
  [ -f "$board/$id.claim" ] || die "no claim '$id' on the board of $top"
  nd="$board/$id.notes"
  mkdir -p "$nd" || die "cannot create $nd"
  tmp="$nd/.tmp.$$"
  if [ "$2" = - ]; then cat > "$tmp"; else printf '%s' "$2" > "$tmp"; fi
  [ -s "$tmp" ] || die "an empty note is not written"
  n=1
  for x in "$nd"/* "$nd"/read/*; do [ -f "$x" ] && n=$((n + 1)); done
  # the name sorts by time: the second it was written, then its number in this claim
  mv -f "$tmp" "$nd/$(printf '%s-%05d-%s' "$now" "$n" "$$")" || die "cannot write the note"
  tmp=""
  echo "note left on $id"
  ;;

notes)
  id=""; sid=""; by_sid=0; take=0
  while [ $# -gt 0 ]; do
    case "$1" in
      --session-id) [ $# -ge 2 ] || usage; sid="$2"; by_sid=1; shift 2 ;;
      --take) take=1; shift ;;
      --*) die "unknown option for notes: $1" 2 ;;
      *) [ -z "$id" ] || usage; id="$1"; check_id "$id"; shift ;;
    esac
  done
  if [ -n "$id" ]; then [ -f "$board/$id.claim" ] || die "no claim '$id' on the board of $top"; fi
  [ -d "$board" ] || exit 0
  for f in "$board"/*.claim; do
    [ -f "$f" ] || continue
    cid="${f##*/}"; cid="${cid%.claim}"
    [ -z "$id" ] || [ "$cid" = "$id" ] || continue
    if [ "$by_sid" = 1 ]; then
      claim_read "$f"
      { [ -n "$sid" ] && [ "$c_sid" = "$sid" ]; } || continue
    fi
    nd="$board/$cid.notes"
    for x in "$nd"/*; do
      [ -f "$x" ] || continue
      name="${x##*/}"
      if [ "$take" = 1 ]; then
        # moved first: a note that two sessions take at once is printed by one of them only
        mkdir -p "$nd/read" && mv "$x" "$nd/read/$name" 2>/dev/null || continue
        x="$nd/read/$name"
      fi
      printf 'NOTE %s %s: ' "$cid" "$(fmt_time "${name%%-*}")"
      cat "$x"
      [ "$(tail -c 1 "$x" | wc -l | tr -d ' ')" = 1 ] || printf '\n'
    done
  done
  ;;

release)
  [ $# = 1 ] || usage
  id="$1"; check_id "$id"
  [ -f "$board/$id.claim" ] || die "no claim '$id' on the board of $top"
  rm -f "$board/$id.claim" || die "cannot remove the claim '$id'"
  rm -rf "$board/$id.notes"
  echo "released $id"
  ;;

prune)
  [ $# = 0 ] || usage
  [ -d "$board" ] || exit 0
  for f in "$board"/*.claim; do
    [ -f "$f" ] || continue
    id="${f##*/}"; id="${id%.claim}"
    claim_read "$f"; claim_state "$f"
    valid_id "$id" || continue   # a file that no claim command wrote is left alone
    [ "$c_state" = stale ] || continue
    rm -f "$f" && rm -rf "$board/$id.notes" && echo "PRUNED $id"
  done
  ;;
esac
exit 0
