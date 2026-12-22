#!/usr/bin/env bash
# task-worktree.sh: one git worktree per parallel task of one repo. Used only when the user turned worktrees on.
#   add    <repo> <feature> <task-id>                            prints the worktree path
#   finish <repo> <feature> <task-id> <message> <path>...        commits those paths there and merges them back
# The repo must sit on a feature branch (not main, master, dev, develop, staging, production) with no tracked changes
# outside docs/handoffs (handoff files are written in the main checkout while tasks run).
# It never pushes, never forces and never deletes unmerged work.
# Exit: 0 ok, 1 refused (nothing changed), 3 the task changed paths outside its list, 4 merge conflict (worktree kept).
die() { echo "task-worktree: $1" >&2; exit "${2:-1}"; }

cmd="${1:-}"; repo="${2:-}"; feature="${3:-}"; id="${4:-}"
case "$cmd" in add|finish) ;; *) die "usage: task-worktree.sh add|finish <repo> <feature> <task-id> [message path...]" ;; esac
for v in "$feature" "$id"; do
  [[ "$v" =~ ^[a-z0-9][a-z0-9-]*$ ]] || die "feature and task id are lower case letters, digits and dashes, got '$v'"
done
top="$(git -C "$repo" rev-parse --show-toplevel 2>/dev/null)" || die "not a git repository: $repo"
base="$(git -C "$top" symbolic-ref --short HEAD 2>/dev/null)" || die "the repo is on a detached HEAD"
case "$base" in main|master|dev|develop|staging|production) die "switch to a feature branch first; '$base' is shared" ;; esac
[ -z "$(git -C "$top" status --porcelain --untracked-files=no -- . ':(exclude)docs/handoffs')" ] || die "tracked files have uncommitted changes in $top; commit or set them aside first"
branch="task/$feature/$id"
tree="${top}-worktrees/$feature-$id"

if [ "$cmd" = add ]; then
  [ -e "$tree" ] && die "worktree already exists: $tree"
  git -C "$top" show-ref --verify --quiet "refs/heads/$branch" && die "branch already exists: $branch"
  git -C "$top" worktree add -q -b "$branch" "$tree" >&2 || die "git worktree add failed"
  echo "$tree"
  exit 0
fi

msg="${5:-}"; [ -n "$msg" ] || die "finish needs a commit message"
shift 5
[ $# -gt 0 ] || die "finish needs the task's paths (a folder ends with /)"
[ -d "$tree" ] || die "no worktree at $tree"

outside=""
check_path() { # <path>: adds it to $outside unless the task's list covers it
  local path="$1" want
  for want in "${wanted[@]}"; do
    case "$want" in
      */) case "$path" in "$want"*) return 0 ;; esac ;;
      *) [ "$path" = "$want" ] && return 0 ;;
    esac
  done
  case " $outside " in *" $path "*) ;; *) outside="$outside $path" ;; esac
}
wanted=("$@")
while IFS= read -r -d '' entry; do check_path "${entry:3}"
done < <(git -C "$tree" status --porcelain -z --untracked-files=all --no-renames)
# What the task committed by itself counts too. Agents are told never to commit, and one that did
# used to get its other files merged without this check ever seeing them.
while IFS= read -r -d '' path; do check_path "$path"
done < <(git -C "$tree" diff --name-only -z --no-renames "$base...HEAD")
[ -z "$outside" ] || die "changed outside the task's paths:$outside" 3

if [ -n "$(git -C "$tree" status --porcelain)" ]; then
  git -C "$tree" add -A || die "git add failed"
  git -C "$tree" commit -q -m "$msg" || die "git commit failed (a hook?)"
fi
[ "$(git -C "$top" rev-list --count "$base..$branch")" != 0 ] || die "the task changed nothing"

if ! git -C "$top" merge -q --no-ff -m "merge $branch" "$branch" >&2; then
  git -C "$top" merge --abort 2>/dev/null
  die "merge conflict with $base; worktree kept at $tree" 4
fi
git -C "$top" worktree remove "$tree" || echo "task-worktree: merged, but the worktree has other files; left at $tree" >&2
[ -d "$tree" ] || git -C "$top" branch -q -d "$branch"
echo "merged $branch into $base"
