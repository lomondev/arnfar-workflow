#!/usr/bin/env bash
# work-tree.sh: one piece of work in a git worktree and a branch work/<id> of its own, merged into its target
# branch when the work is accepted. The claim on the work board (work-board.sh) holds its paths meanwhile.
#   start     <repo> <id> <target> [--title <t>] [--session <name>] [--overlap-ok] [<path>...]
#             claims the paths (exit 5 on an overlap with an active claim unless --overlap-ok), then adds the
#             worktree <main checkout>-worktrees/work-<id> on a new branch work/<id> from the local branch
#             <target>. Prints only the worktree path. The main checkout may hold changes: nothing there is touched.
#             The target is a local branch of exactly that name, as git lists it, and no symbolic ref: another
#             spelling of a branch on a disk that ignores case (MAIN), or a name that points to another branch,
#             is refused by every command.
#   sync      <repo> <id> <message>
#             in the worktree: the claim is marked as alive (a claim that went stale while another claim took
#             its paths: the OVERLAP lines and exit 5, nothing committed). Every changed path must be inside the
#             paths of the claim (exit 3 after one OUTSIDE <path> line each; a claim with no paths skips this test
#             and the files it commits are listed on stderr), what is uncommitted is committed with <message>,
#             then the target is merged into work/<id> (subject "Merge branch '<target>' into work/<id>"). Prints
#             "in sync with <target>" or "merged <target>: <n> new commits" (then verify must run again before
#             integrate). A conflict aborts that merge, prints CONFLICT <path> lines and exits 4: the commit
#             stays, nothing is lost.
#   integrate <repo> <id>
#             fast-forwards the target to work/<id>, removes the worktree, deletes the merged branch, releases
#             the claim. Prints "merged work/<id> into <target> at <short sha>". It needs a clean worktree, a
#             commit that the target lacks, and the tip of the target inside work/<id> (exit 6: run sync, then
#             verify, then integrate). It refuses the targets main, master, prod, production, staging and
#             release/* (in any letter case) and prints the two git commands a person runs for them. The branch
#             is deleted only while it still is the commit that was merged, and the worktree is removed only
#             while it holds nothing newer: work that arrives after the merge stays, with its branch, its
#             worktree and its claim. Removing the worktree deletes the files git ignores there (they are listed
#             on stderr first). Run it from the main checkout: the folder of the worktree is gone afterwards.
# It never pushes, never forces, never deletes unmerged work, and never touches the branch or the files of the
# main checkout except a fast-forward of the target when the target is checked out there. It never reads
# AGENTS.md: it merges into the base branch the claim names, and that this is the branch of the key
# "integrate:" is a rule the session follows (skill work-board, section 6).
# Exit: 0 ok, 1 refused (nothing changed), 2 usage, 3 changed outside the claim, 4 merge conflict, 5 overlap,
# 6 not ready (run sync, then verify, then integrate).
case "$0" in */*) here="${0%/*}" ;; *) here=. ;; esac
wb="$(cd "$here" 2>/dev/null && pwd -P)/work-board.sh"
top=""; common=""; board=""; c_branch=""; c_tree=""; c_base=""; c_paths=()
# shellcheck source=/dev/null
. "$wb" || { echo "work-tree: cannot read $wb" >&2; exit 1; }
die() { echo "work-tree: $1" >&2; exit "${2:-1}"; }   # the functions read above report under this name

usage() {
  echo "usage: work-tree.sh start <repo> <id> <target> [--title <t>] [--session <name>] [--overlap-ok] [<path>...]" >&2
  echo "       work-tree.sh sync <repo> <id> <message> | integrate <repo> <id>" >&2
  exit 2
}

cmd="${1:-}"; repo="${2:-}"; id="${3:-}"
case "$cmd" in start|sync|integrate) ;; *) usage ;; esac
{ [ -n "$repo" ] && [ -n "$id" ]; } || usage
shift 3
check_id "$id"
board_open "$repo"
# the main checkout: the worktrees sit beside it, and it stays when a worktree is removed
case "$common" in
  */.git) main="${common%/.git}" ;;
  *) IFS= read -r main < <(git -C "$top" worktree list --porcelain 2>/dev/null); main="${main#worktree }" ;;
esac
[ -n "$main" ] && [ -d "$main" ] || main="$top"
branch="work/$id"
tree="${main}-worktrees/work-$id"
claim="$board/$id.claim"

has_branch() { git -C "$main" show-ref --verify --quiet "refs/heads/$1"; }
is_target() { # <name>: a local branch of exactly this name, as git lists it, and no symbolic ref
  # show-ref follows another spelling of the name on a disk that ignores case (MAIN is main there) and follows a
  # symbolic ref (a "dev" that points to main), so a merge into such a name would move main.
  git -C "$main" for-each-ref --format='%(refname)' refs/heads 2>/dev/null | grep -qxF "refs/heads/$1" || return 1
  ! git -C "$main" symbolic-ref -q "refs/heads/$1" >/dev/null 2>&1
}

worktree_of() { # <branch>: prints the worktree that has it checked out, nothing when none has
  local l w=""
  while IFS= read -r l; do
    case "$l" in
      "worktree "*) w="${l#worktree }" ;;
      "branch refs/heads/$1") printf '%s' "$w"; return 0 ;;
    esac
  done < <(git -C "$main" worktree list --porcelain)
}

load_work() { # reads the claim of this work: sets target, checks that the claim is one that start wrote
  [ -f "$claim" ] || die "no claim '$id' on the board of $main; start the work first"
  claim_read "$claim"
  target="$c_base"
  [ -n "$target" ] || die "the claim '$id' names no base branch; it was not made by work-tree.sh start"
  [ "$c_branch" = "$branch" ] || die "the claim '$id' is not on $branch (it names '${c_branch:-no branch}'); it was not made by work-tree.sh start"
}

need_tree() { # the worktree of this work is there, on its branch, and the target still is a local branch
  local cur
  [ -n "$c_tree" ] && [ -d "$c_tree" ] || die "the worktree of '$id' is gone (${c_tree:-none})"
  tree="$c_tree"
  cur="$(git -C "$tree" symbolic-ref --short HEAD 2>/dev/null)"
  [ "$cur" = "$branch" ] || die "$tree is on '${cur:-a detached HEAD}', not on $branch"
  is_target "$target" || die "no local branch '$target' to merge into (the name as git lists it, and no symbolic ref)"
}

case "$cmd" in
start)
  target="${1:-}"; [ -n "$target" ] || usage
  shift
  args=(claim "$top" "$id" --base "$target"); paths=(); only_paths=0
  while [ $# -gt 0 ]; do
    if [ "$only_paths" = 0 ]; then
      case "$1" in
        --title|--session) [ $# -ge 2 ] || usage; args+=("$1" "$2"); shift 2; continue ;;
        --overlap-ok) args+=("$1"); shift; continue ;;
        --) only_paths=1; shift; continue ;;
        --*) die "unknown option for start: $1" 2 ;;
      esac
    fi
    paths[${#paths[@]}]="$1"; shift
  done
  is_target "$target" || die "the target must be a local branch; there is no branch '$target' in $main (the name as git lists it, and no symbolic ref)"
  [ -e "$tree" ] && die "worktree already exists: $tree"
  has_branch "$branch" && die "branch already exists: $branch"
  keep=""
  if [ -f "$claim" ]; then
    claim_read "$claim"
    [ -z "$c_tree" ] || die "the work '$id' is on the board with a worktree already ($c_tree); release it first"
    keep="$board/.$id.claim.keep.$$"
    cp "$claim" "$keep" || die "cannot copy the claim '$id'"
  fi
  undo() { # puts the board back as it was before this start
    if [ -n "$keep" ]; then mv -f "$keep" "$claim"; else bash "$wb" release "$top" "$id" >/dev/null 2>&1; fi
  }
  # The claim is written without branch and worktree first: a claim that names a branch that is not there
  # yet is stale, and a stale claim does not block a second session.
  bash "$wb" "${args[@]}" -- "${paths[@]}" >&2; rc=$?
  if [ "$rc" != 0 ]; then
    [ -z "$keep" ] || rm -f "$keep"
    exit "$rc"
  fi
  if ! git -C "$main" worktree add -q -b "$branch" "$tree" "refs/heads/$target" >&2; then
    undo
    die "git worktree add failed; the claim '$id' is back as it was"
  fi
  if ! bash "$wb" claim "$top" "$id" --branch "$branch" --worktree "$tree" >/dev/null; then
    # the branch was made a moment ago from the target: it is deleted only while it still is that commit
    git -C "$main" worktree remove "$tree" >&2 &&
      git -C "$main" update-ref -d "refs/heads/$branch" "$(git -C "$main" rev-parse -q --verify "refs/heads/$target")" >&2
    undo
    die "could not write the claim '$id'; the worktree was removed again"
  fi
  [ -z "$keep" ] || rm -f "$keep"
  echo "$tree"
  ;;

sync)
  [ $# = 1 ] || usage
  msg="$1"; [ -n "$msg" ] || die "sync needs a commit message" 2
  load_work; need_tree
  git -C "$tree" rev-parse -q --verify MERGE_HEAD >/dev/null 2>&1 &&
    die "a merge is in progress in $tree: finish it (git commit) or abort it (git merge --abort), then run sync again"
  # The claim is alive. One that went stale blocked nobody meanwhile: when another claim took its paths, the
  # board says so (exit 5) and nothing is committed.
  out="$(bash "$wb" claim "$top" "$id" 2>&1)"; rc=$?
  if [ "$rc" = 5 ]; then
    printf '%s\n' "$out" | grep '^OVERLAP '
    die "the claim '$id' went stale and another session holds these paths now; nothing was committed. Ask the person (send the work there, wait, or go on separately: work-board.sh claim <repo> $id --overlap-ok), then run sync again" 5
  fi
  [ "$rc" = 0 ] || echo "work-tree: the claim '$id' could not be marked as alive: $out" >&2

  if [ "${#c_paths[@]}" -gt 0 ]; then
    outside=()
    check_path() { # <path>: adds it to the list unless the claim covers it
      local path="$1" want
      for want in "${c_paths[@]}"; do
        want="${want%/}"
        [ "$path" = "$want" ] && return 0
        case "$path" in "$want"/*) return 0 ;; esac
      done
      for want in "${outside[@]}"; do [ "$want" = "$path" ] && return 0; done
      outside[${#outside[@]}]="$path"
    }
    while IFS= read -r -d '' entry; do check_path "${entry:3}"
    done < <(git -C "$tree" status --porcelain -z --untracked-files=all --no-renames)
    # What the session committed by itself counts too.
    while IFS= read -r -d '' path; do check_path "$path"
    done < <(git -C "$tree" diff --name-only -z --no-renames "refs/heads/$target...HEAD")
    if [ "${#outside[@]}" -gt 0 ]; then
      for path in "${outside[@]}"; do printf 'OUTSIDE %s\n' "$path"; done
      die "${#outside[@]} changed path(s) outside the claim '$id'; nothing was committed. Add them to the claim (work-board.sh claim) or take the change out" 3
    fi
  fi

  if [ -n "$(git -C "$tree" status --porcelain)" ]; then
    if [ "${#c_paths[@]}" = 0 ]; then
      # no path to test against: the person sees what goes into the commit
      {
        echo "work-tree: the claim '$id' names no path, so every changed file that git does not ignore is committed:"
        git -C "$tree" status --porcelain --untracked-files=all --no-renames | sed 's/^/  /'
      } >&2
    fi
    git -C "$tree" add -A || die "git add failed"
    git -C "$tree" commit -q -m "$msg" >&2 || die "git commit failed (a hook, or no user.name and user.email)"
  fi

  n="$(git -C "$tree" rev-list --count "HEAD..refs/heads/$target")" || die "cannot compare $branch with $target"
  if [ "$n" = 0 ]; then
    echo "in sync with $target"
    exit 0
  fi
  if ! out="$(git -C "$tree" merge -q --no-edit -m "Merge branch '$target' into $branch" "refs/heads/$target" 2>&1)"; then
    hit=0
    while IFS= read -r -d '' path; do printf 'CONFLICT %s\n' "$path"; hit=1
    done < <(git -C "$tree" diff --name-only -z --diff-filter=U)
    git -C "$tree" merge --abort 2>/dev/null
    if [ "$hit" = 0 ]; then
      printf '%s\n' "$out" >&2
      die "git could not merge $target into $branch; the merge was taken back"
    fi
    die "merge conflict with $target; the merge was taken back and your commit stays on $branch. Resolve it in $tree on the person's yes (git merge $target, fix, verify, git commit), then run sync again" 4
  fi
  echo "merged $target: $n new commits"
  ;;

integrate)
  [ $# = 0 ] || usage
  load_work
  # the names are refused in any letter case: on a disk that ignores case "Main" is the branch main
  low="$(printf '%s' "$target" | tr '[:upper:]' '[:lower:]')"
  case "$low" in
    main|master|prod|production|staging|release/*)
      {
        echo "work-tree: '$target' is merged by a person, never by this tool. After sync and verify, a person runs in $main:"
        echo "  git switch $target"
        echo "  git merge --ff-only $branch"
      } >&2
      exit 1 ;;
  esac
  need_tree
  [ -z "$(git -C "$tree" status --porcelain)" ] || die "uncommitted work in $tree: run sync, then verify, then integrate" 6
  ahead="$(git -C "$main" rev-list --count "refs/heads/$target..refs/heads/$branch")" || die "cannot compare $branch with $target"
  [ "$ahead" != 0 ] || die "nothing to merge: $branch has no commit that $target lacks"
  moved="$target moved since the last sync: run sync, then verify, then integrate"
  git -C "$main" merge-base --is-ancestor "refs/heads/$target" "refs/heads/$branch" || die "$moved" 6

  lock_take   # one integrate at a time: the test and the fast-forward are one step
  git -C "$main" merge-base --is-ancestor "refs/heads/$target" "refs/heads/$branch" || die "$moved" 6
  sha="$(git -C "$main" rev-parse --verify -q "refs/heads/$branch")" || die "cannot read $branch"
  where="$(worktree_of "$target")"
  if [ -n "$where" ]; then
    [ -d "$where" ] || die "$target is checked out in a worktree that is gone ($where); run git worktree prune"
    out="$(git -C "$where" merge --ff-only -q "refs/heads/$branch" 2>&1)" || {
      printf '%s\n' "$out" >&2
      die "git refused to fast-forward $target in $where; nothing changed"
    }
  else
    out="$(git -C "$main" fetch -q --no-tags . "refs/heads/$branch:refs/heads/$target" 2>&1)" || {
      printf '%s\n' "$out" >&2
      die "git refused to fast-forward $target; nothing changed"
    }
  fi
  lock_drop

  short="$(git -C "$main" rev-parse --short "$sha")"
  cd "$main" 2>/dev/null || cd / || exit 1   # this process may sit in the worktree that is removed now
  # Work that arrived after the merge (a commit, or a changed file) stays: the worktree, the branch and the claim
  # are left for the next sync and integrate.
  tip="$(git -C "$tree" rev-parse -q --verify HEAD 2>/dev/null)"
  if [ "$tip" != "$sha" ] || [ -n "$(git -C "$tree" status --porcelain 2>/dev/null)" ]; then
    echo "work-tree: merged at $short, but $tree got new work after the merge; the worktree, $branch and the claim '$id' are left. Run sync, verify and integrate again for the rest" >&2
    echo "merged $branch into $target at $short"
    exit 0
  fi
  # git removes the files it ignores with the worktree (dependencies, build output, a local .env): name them first
  ign="$(git -C "$tree" status --porcelain --ignored 2>/dev/null | sed -n 's/^!! /  /p')"
  if [ -n "$ign" ]; then
    {
      echo "work-tree: removing $tree deletes these files that git ignores there:"
      printf '%s\n' "$ign" | sed -n '1,20p'
      n="$(printf '%s\n' "$ign" | wc -l | tr -d ' ')"
      [ "$n" -le 20 ] || echo "  and $((n - 20)) more"
    } >&2
  fi
  if git -C "$main" worktree remove "$tree" 2>/dev/null && [ ! -d "$tree" ]; then
    # The branch is deleted only while it still is the commit that was merged: a commit that landed on it after
    # the merge is in no other branch, so a branch that moved is left.
    if ! git -C "$main" update-ref -d "refs/heads/$branch" "$sha" 2>/dev/null; then
      echo "work-tree: merged at $short, but $branch moved after the merge; the branch and the claim '$id' are left" >&2
      echo "merged $branch into $target at $short"
      exit 0
    fi
  else
    echo "work-tree: merged at $short, but git did not remove the worktree; it, $branch and the claim '$id' are left at $tree" >&2
    echo "merged $branch into $target at $short"
    exit 0
  fi
  rel="$main"; [ -d "$top" ] && rel="$top"
  bash "$wb" release "$rel" "$id" >/dev/null || echo "work-tree: merged, but the claim '$id' was not released" >&2
  echo "merged $branch into $target at $short"
  ;;
esac
exit 0
