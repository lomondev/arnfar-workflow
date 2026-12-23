# shellcheck shell=bash
# work-board.sh and work-tree.sh (0.17.0): the board of claims that the sessions of one repo share, and one piece of
# work in a worktree of its own that is merged into its target. Every case runs the tools on scratch repos:
# the board (claim, overlap, update, list, stale, notes, release, prune, the lock), then start, sync and integrate.
# A case that fails names what broke and prints what the tool said.
# Cases added after the review of 0.17.0: paths that name the same file ("/./", a "/." at the end, another case
# where core.ignorecase is true), a stale claim that comes back, GIT_DIR in the environment, 500 paths against
# 500 in a few seconds, prune and a file no claim command wrote; a target in another spelling (MAIN, Main) or
# that is a symbolic ref to main, a commit that lands after the merge, the lock of integrate, the subject of the
# merge commit, the files git ignores, and the words work-tree.sh must never hold (force, push).
wkb_cases() { # every case; it runs only when mktemp gave a folder (wkb_d is that folder with its links resolved)
wkb_b="$PWD/tools/work-board.sh"; wkb_t="$PWD/tools/work-tree.sh"
wkb_sid=sess-1; wkb_h=24
wkb_board() { wkb_o="$(CLAUDE_CODE_SESSION_ID="$wkb_sid" WORK_BOARD_STALE_HOURS="$wkb_h" bash "$wkb_b" "$@" 2>&1)"; wkb_rc=$?; }
wkb_tree() { wkb_o="$(CLAUDE_CODE_SESSION_ID="$wkb_sid" WORK_BOARD_STALE_HOURS="$wkb_h" bash "$wkb_t" "$@" 2>&1)"; wkb_rc=$?; }
wkb_start() { wkb_o="$(CLAUDE_CODE_SESSION_ID="$wkb_sid" WORK_BOARD_STALE_HOURS="$wkb_h" bash "$wkb_t" start "$@" 2>/dev/null)"; wkb_rc=$?; }
wkb_has() { printf '%s\n' "$wkb_o" | grep -qE -- "$1"; }
wkb_say() { printf '%s, exit %s' "$(printf '%s' "$wkb_o" | tr '\n' '|')" "$wkb_rc"; }
wkb_git() { git -c user.name=t -c user.email=t@example.com -c commit.gpgsign=false "$@"; }
wkb_repo() { # <dir>: a repo with main and dev on one commit, an identity of its own and no hooks
  git init -q -b main "$1" && git -C "$1" config user.name t && git -C "$1" config user.email t@example.com &&
    git -C "$1" config commit.gpgsign false && git -C "$1" config core.hooksPath /dev/null &&
    mkdir -p "$1/src" "$1/docs" && echo one > "$1/src/a.ts" && echo x > "$1/docs/x.md" && echo n > "$1/notes.txt" &&
    wkb_git -C "$1" add -A && wkb_git -C "$1" commit -qm init && git -C "$1" branch dev
}
wkb_file() { sed 's/^started=[0-9][0-9]*$/started=N/' "$wkb_bd/$1.claim" 2>/dev/null | tr '\n' '|'; }   # a claim on one line
wkb_tip() { git -C "$wkb_r" rev-parse -q --verify "refs/heads/$1" 2>/dev/null; }
wkb_count() { find "$1" -maxdepth 1 -type f 2>/dev/null | wc -l | tr -d ' '; }

# ---- the board ----
wkb_r="$wkb_d/r 1"; wkb_bd="$wkb_r/.git/arnfar-work"
wkb_repo "$wkb_r" || bad "work-board check: the scratch repo could not be made"
# no board yet, not a repo, no command, ids
wkb_board list "$wkb_r"; { [ "$wkb_rc" = 0 ] && [ -z "$wkb_o" ] && [ ! -e "$wkb_bd" ]; } || bad "work-board list: with no board it must print nothing, exit 0 and create nothing: $(wkb_say)"
wkb_board overlap "$wkb_r" src/a; { [ "$wkb_rc" = 0 ] && [ -z "$wkb_o" ]; } || bad "work-board overlap: with no board it must print nothing and exit 0: $(wkb_say)"
wkb_board list "$wkb_d"; [ "$wkb_rc" = 1 ] || bad "work-board: a folder that is not a git repo must exit 1: $(wkb_say)"
wkb_board frobnicate "$wkb_r"; [ "$wkb_rc" = 2 ] || bad "work-board: an unknown command must exit 2: $(wkb_say)"
wkb_long=aaaaaaaaaa; wkb_long="$wkb_long$wkb_long$wkb_long$wkb_long$wkb_long$wkb_long"
for wkb_x in Bad ../x -x "${wkb_long}a"; do
  wkb_board claim "$wkb_r" "$wkb_x" p0
  { [ "$wkb_rc" = 2 ] && [ -z "$(ls "$wkb_bd" 2>/dev/null)" ]; } || bad "work-board claim: the id '$wkb_x' must be refused with exit 2 and nothing written: $(wkb_say)"
done
wkb_board claim "$wkb_r" "$wkb_long" p0; { [ "$wkb_rc" = 0 ] && [ -f "$wkb_bd/$wkb_long.claim" ]; } || bad "work-board claim: an id of 60 characters must be accepted: $(wkb_say)"
wkb_board release "$wkb_r" "$wkb_long"
# a claim: every field, paths with a space, the session id from the environment
wkb_board claim "$wkb_r" one --title "first work" --session alpha src/a "docs/my file.md" lib/
{ [ "$wkb_rc" = 0 ] && [ "$(wkb_file one)" = "id=one|title=first work|session=alpha|session_id=sess-1|branch=|worktree=|base=|started=N|path=src/a|path=docs/my file.md|path=lib/|" ]; } || bad "work-board claim: the claim file must hold id, title, session, session_id, branch, worktree, base, started and one path line each: $(wkb_file one) $(wkb_say)"
# overlap: an equal path, a folder that holds the path (both ways), no hit for names that only start alike
wkb_board overlap "$wkb_r" src/a; { [ "$wkb_rc" = 5 ] && [ "$wkb_o" = "OVERLAP one session=alpha branch=-: src/a ~ src/a" ]; } || bad "work-board overlap: an equal path must give one OVERLAP line and exit 5: $(wkb_say)"
wkb_board overlap "$wkb_r" lib/x.ts; { [ "$wkb_rc" = 5 ] && [ "$wkb_o" = "OVERLAP one session=alpha branch=-: lib/x.ts ~ lib/" ]; } || bad "work-board overlap: a path inside a claimed folder must overlap, exit 5: $(wkb_say)"
wkb_board overlap "$wkb_r" src/; { [ "$wkb_rc" = 5 ] && [ "$wkb_o" = "OVERLAP one session=alpha branch=-: src/ ~ src/a" ]; } || bad "work-board overlap: a folder that holds a claimed path must overlap, exit 5: $(wkb_say)"
wkb_board overlap "$wkb_r" src/ab src/a.ts "docs/my file" lib2/; { [ "$wkb_rc" = 0 ] && [ -z "$wkb_o" ]; } || bad "work-board overlap: src/ab and src/a.ts beside a claimed src/a, and lib2/ beside lib/, do not overlap: $(wkb_say)"
wkb_board overlap "$wkb_r" --except one src/a; { [ "$wkb_rc" = 0 ] && [ -z "$wkb_o" ]; } || bad "work-board overlap: --except must leave that claim out: $(wkb_say)"
wkb_board overlap "$wkb_r" ./src//a "$wkb_r/lib/y"; { [ "$wkb_rc" = 5 ] && wkb_has '^OVERLAP one .*: src/a ~ src/a$' && wkb_has ': lib/y ~ lib/$'; } || bad "work-board overlap: ./ before a path, a double slash and a full path below the repo must be read as the same path: $(wkb_say)"
wkb_board overlap "$wkb_r" src/./a lib/. ./lib/./deep/./f.ts; { [ "$wkb_rc" = 5 ] && wkb_has '^OVERLAP one .*: src/a ~ src/a$' && wkb_has ': lib/ ~ lib/$' && wkb_has ': lib/deep/f.ts ~ lib/$'; } || bad "work-board overlap: '/./' inside a path and '/.' at its end must be read away (src/./a is src/a, lib/. is lib/): $(wkb_say)"
wkb_board claim "$wkb_r" dots src/./q/. ; { [ "$wkb_rc" = 0 ] && grep -qx 'path=src/q/' "$wkb_bd/dots.claim"; } || bad "work-board claim: the path src/./q/. must be stored as src/q/: $(wkb_file dots) $(wkb_say)"
wkb_board release "$wkb_r" dots
# a disk that does not tell upper from lower case: git says so in core.ignorecase, and the paths are compared that way
wkb_ic="$(git -C "$wkb_r" config --get core.ignorecase 2>/dev/null)"
git -C "$wkb_r" config core.ignorecase true
wkb_board overlap "$wkb_r" SRC/A Lib/x.ts; { [ "$wkb_rc" = 5 ] && wkb_has '^OVERLAP one .*: SRC/A ~ src/a$' && wkb_has ': Lib/x.ts ~ lib/$'; } || bad "work-board overlap: with core.ignorecase true, paths that differ only in case name the same file and must overlap: $(wkb_say)"
git -C "$wkb_r" config core.ignorecase false
wkb_board overlap "$wkb_r" SRC/A Lib/x.ts; { [ "$wkb_rc" = 0 ] && [ -z "$wkb_o" ]; } || bad "work-board overlap: with core.ignorecase false, paths that differ in case are different files: $(wkb_say)"
if [ -n "$wkb_ic" ]; then git -C "$wkb_r" config core.ignorecase "$wkb_ic"; else git -C "$wkb_r" config --unset core.ignorecase; fi
wkb_board overlap "$wkb_r" ../x; [ "$wkb_rc" = 2 ] || bad "work-board overlap: a path that leaves the repo must exit 2: $(wkb_say)"
# exit 5 writes nothing; --overlap-ok writes
wkb_board claim "$wkb_r" two --session beta src/
{ [ "$wkb_rc" = 5 ] && wkb_has '^OVERLAP one session=alpha branch=-: src/ ~ src/a$' && [ ! -e "$wkb_bd/two.claim" ] && [ ! -e "$wkb_bd/.lock" ]; } || bad "work-board claim: an overlap with an active claim must print the OVERLAP line, exit 5, write no claim and leave no lock: $(wkb_say)"
wkb_board claim "$wkb_r" two --session beta --overlap-ok src/
{ [ "$wkb_rc" = 0 ] && [ -f "$wkb_bd/two.claim" ]; } || bad "work-board claim: --overlap-ok must write the claim although it overlaps: $(wkb_say)"
# an update keeps started, the notes, the session and its id; the paths given replace the paths
wkb_txt='say "hi" \n C:\dir
second line'
wkb_board note "$wkb_r" one "$wkb_txt"; [ "$wkb_rc" = 0 ] || bad "work-board note: a note on a claim must be written: $(wkb_say)"
wkb_x="$(( $(date +%s) - 3725 ))"
sed "s/^started=.*/started=$wkb_x/" "$wkb_bd/one.claim" > "$wkb_d/x" && mv "$wkb_d/x" "$wkb_bd/one.claim"
wkb_old="$(tr '\n' '|' < "$wkb_bd/one.claim")"
wkb_board claim "$wkb_r" one src/z
{ [ "$wkb_rc" = 5 ] && [ "$(tr '\n' '|' < "$wkb_bd/one.claim")" = "$wkb_old" ]; } || bad "work-board claim: an update whose new path overlaps another claim must exit 5 and leave the claim as it was: $(wkb_say)"
wkb_sid=sess-2
wkb_board claim "$wkb_r" one --title "new title" app/z "docs/my file.md"
{ [ "$wkb_rc" = 0 ] && [ "$(tr '\n' '|' < "$wkb_bd/one.claim")" = "id=one|title=new title|session=alpha|session_id=sess-1|branch=|worktree=|base=|started=$wkb_x|path=app/z|path=docs/my file.md|" ] && [ "$(wkb_count "$wkb_bd/one.notes")" = 1 ]; } || bad "work-board claim: an update must keep started, the note, the session and its id, and replace the paths: $(tr '\n' '|' < "$wkb_bd/one.claim") $(wkb_say)"
wkb_board claim "$wkb_r" one
{ [ "$wkb_rc" = 0 ] && [ "$(wkb_file one)" = "id=one|title=new title|session=alpha|session_id=sess-1|branch=|worktree=|base=|started=N|path=app/z|path=docs/my file.md|" ]; } || bad "work-board claim: an update with no path must keep the paths: $(wkb_file one) $(wkb_say)"
wkb_sid=sess-1
# list: the CLAIM line, the paths below it, --brief
wkb_board list "$wkb_r"
[ "$wkb_o" = "CLAIM one state=active session=alpha branch=- worktree=- base=- age=1h2m paths=2 notes=1 | new title
  app/z
  docs/my file.md
CLAIM two state=active session=beta branch=- worktree=- base=- age=0h0m paths=1 notes=0 | -
  src/" ] || bad "work-board list: one CLAIM line per claim (state, session, branch, worktree, base, age, paths, notes, title), then its paths with two spaces before each: $(wkb_say)"
wkb_board list "$wkb_r" --brief
{ [ "$(printf '%s\n' "$wkb_o" | wc -l | tr -d ' ')" = 2 ] && [ "$(printf '%s\n' "$wkb_o" | grep -c '^CLAIM ')" = 2 ]; } || bad "work-board list --brief: only the CLAIM lines: $(wkb_say)"
# stale: the worktree is gone, the branch is gone, the file is old; a stale claim is shown and never blocks
wkb_board claim "$wkb_r" three --worktree "$wkb_d/gone" p3
wkb_board claim "$wkb_r" four --branch nope p4
wkb_board claim "$wkb_r" five --branch dev --worktree "$wkb_r" p5
touch -t 202001010000 "$wkb_bd/two.claim"
wkb_board list "$wkb_r" --brief
wkb_has '^CLAIM three state=stale .* worktree=.*/gone ' || bad "work-board list: a claim whose worktree folder is gone must be stale: $(wkb_say)"
wkb_has '^CLAIM four state=stale .* branch=nope ' || bad "work-board list: a claim whose branch is not a local branch must be stale: $(wkb_say)"
wkb_has '^CLAIM two state=stale ' || bad "work-board list: a claim whose file was not written for 24 hours must be stale: $(wkb_say)"
{ wkb_has '^CLAIM five state=active session=- branch=dev ' && wkb_has '^CLAIM one state=active '; } || bad "work-board list: a claim with a branch and a worktree that are there, and a new claim, must be active: $(wkb_say)"
wkb_board overlap "$wkb_r" p3 src/q
{ [ "$wkb_rc" = 0 ] && wkb_has '^STALE-OVERLAP three session=- branch=-: p3 ~ p3$' && wkb_has '^STALE-OVERLAP two session=beta branch=-: src/q ~ src/$' && ! wkb_has '^OVERLAP '; } || bad "work-board overlap: a hit with a stale claim must print STALE-OVERLAP and exit 0: $(wkb_say)"
wkb_board claim "$wkb_r" six p4; [ "$wkb_rc" = 0 ] || bad "work-board claim: a stale claim must not block a new claim of its path: $(wkb_say)"
wkb_h=0; wkb_board list "$wkb_r" --brief; wkb_h=24
{ [ -n "$wkb_o" ] && ! wkb_has ' state=active '; } || bad "work-board list: with WORK_BOARD_STALE_HOURS=0 every claim must be stale: $(wkb_say)"
# notes: the text is stored byte for byte (quotes, backslashes, a line break), printed, and taken once
printf 'from stdin\n' | bash "$wkb_b" note "$wkb_r" one - >/dev/null 2>&1 || bad "work-board note: the text '-' must read the note from stdin"
wkb_board note "$wkb_r" nobody text; { [ "$wkb_rc" = 1 ] && [ ! -e "$wkb_bd/nobody.notes" ]; } || bad "work-board note: an unknown id must be refused with exit 1: $(wkb_say)"
wkb_x="$(find "$wkb_bd/one.notes" -maxdepth 1 -type f | sort | head -1)"
printf '%s' "$wkb_txt" | cmp -s - "$wkb_x" || bad "work-board note: the note file must hold the text byte for byte (quotes, backslashes and a line break)"
wkb_board notes "$wkb_r" one
wkb_want='NOTE one T: say "hi" \n C:\dir|second line|NOTE one T: from stdin|'
{ [ "$wkb_rc" = 0 ] && [ "$(printf '%s\n' "$wkb_o" | sed 's/^NOTE one [0-9T:-]*: /NOTE one T: /' | tr '\n' '|')" = "$wkb_want" ] && wkb_has '^NOTE one [0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}: say '; } || bad "work-board notes: each unread note as 'NOTE <id> <time>: <text>', oldest first, the text unchanged: $(wkb_say)"
wkb_board notes "$wkb_r" --session-id nobody --take
{ [ "$wkb_rc" = 0 ] && [ -z "$wkb_o" ] && [ "$(wkb_count "$wkb_bd/one.notes")" = 2 ]; } || bad "work-board notes: --session-id of another session must print nothing and take nothing: $(wkb_say)"
wkb_board notes "$wkb_r" --session-id sess-1 --take
{ [ "$(printf '%s\n' "$wkb_o" | sed 's/^NOTE one [0-9T:-]*: /NOTE one T: /' | tr '\n' '|')" = "$wkb_want" ] && [ "$(wkb_count "$wkb_bd/one.notes")" = 0 ] && [ "$(wkb_count "$wkb_bd/one.notes/read")" = 2 ]; } || bad "work-board notes --session-id --take: the notes of that session's claims must be printed and moved to read/: $(wkb_say)"
wkb_board notes "$wkb_r" one; { [ "$wkb_rc" = 0 ] && [ -z "$wkb_o" ]; } || bad "work-board notes: a note that was taken must not be printed again: $(wkb_say)"
wkb_board list "$wkb_r" --brief; wkb_has '^CLAIM one .* notes=0 ' || bad "work-board list: notes= counts the unread notes only: $(wkb_say)"
# release and prune
wkb_board release "$wkb_r" one; { [ "$wkb_rc" = 0 ] && [ ! -e "$wkb_bd/one.claim" ] && [ ! -e "$wkb_bd/one.notes" ]; } || bad "work-board release: the claim and its notes must be removed: $(wkb_say)"
wkb_board release "$wkb_r" one; [ "$wkb_rc" = 1 ] || bad "work-board release: an unknown id must exit 1: $(wkb_say)"
wkb_board prune "$wkb_r"
{ [ "$wkb_rc" = 0 ] && [ "$(printf '%s\n' "$wkb_o" | sort | tr '\n' '|')" = "PRUNED four|PRUNED three|PRUNED two|" ] && [ "$(cd "$wkb_bd" && printf '%s|' *.claim)" = "five.claim|six.claim|" ]; } || bad "work-board prune: every stale claim must be removed with one PRUNED line, and the active ones stay: $(wkb_say), left: $(ls "$wkb_bd" | tr '\n' ' ')"
# prune leaves a file that no claim command wrote, however old it is
: > "$wkb_bd/Not_An_Id.claim"; touch -t 202001010000 "$wkb_bd/Not_An_Id.claim"
wkb_board prune "$wkb_r"; { [ "$wkb_rc" = 0 ] && [ -z "$wkb_o" ] && [ -f "$wkb_bd/Not_An_Id.claim" ]; } || bad "work-board prune: a file on the board that no claim command wrote (Not_An_Id.claim) must be left alone: $(wkb_say)"
rm -f "$wkb_bd/Not_An_Id.claim"
# a stale claim that comes back: its paths are tested like new ones, so two active claims never hold one path
# unless a person said so (--overlap-ok)
wkb_board claim "$wkb_r" old9 q9/; touch -t 202001010000 "$wkb_bd/old9.claim"
wkb_board claim "$wkb_r" new9 q9/a.ts; { [ "$wkb_rc" = 0 ] && wkb_has '^STALE-OVERLAP old9 '; } || bad "work-board claim: a stale claim must not block a new claim of its path: $(wkb_say)"
wkb_board claim "$wkb_r" old9
{ [ "$wkb_rc" = 5 ] && wkb_has '^OVERLAP new9 session=- branch=-: q9/ ~ q9/a.ts$' && wkb_has 'went stale'; } || bad "work-board claim: a stale claim written again with no path, while another active claim holds its path, must print the OVERLAP line and exit 5: $(wkb_say)"
wkb_board list "$wkb_r" --brief; { wkb_has '^CLAIM old9 state=stale ' && wkb_has '^CLAIM new9 state=active '; } || bad "work-board claim: after that exit 5 the claim must still be stale (two active claims would hold q9/a.ts): $(wkb_say)"
wkb_board claim "$wkb_r" old9 --overlap-ok; wkb_board list "$wkb_r" --brief
wkb_has '^CLAIM old9 state=active ' || bad "work-board claim: --overlap-ok must bring the stale claim back although its path is held: $(wkb_say)"
wkb_board claim "$wkb_r" old8 q8/; touch -t 202001010000 "$wkb_bd/old8.claim"
wkb_board claim "$wkb_r" old8; wkb_x="$wkb_rc"; wkb_board list "$wkb_r" --brief
{ [ "$wkb_x" = 0 ] && wkb_has '^CLAIM old8 state=active .* paths=1 '; } || bad "work-board claim: a stale claim whose paths nobody else holds must come back as active with its paths: $(wkb_say)"
for wkb_x in old9 new9 old8; do wkb_board release "$wkb_r" "$wkb_x"; done
# GIT_DIR of the environment (set inside a git hook) must not send the call to the board of another repo
wkb_g="$wkb_d/g"
if wkb_repo "$wkb_g"; then
  wkb_o="$(GIT_DIR="$wkb_r/.git" GIT_WORK_TREE="$wkb_r" CLAUDE_CODE_SESSION_ID="$wkb_sid" bash "$wkb_b" claim "$wkb_g" gd1 p5 2>&1)"; wkb_rc=$?
  { [ "$wkb_rc" = 0 ] && [ -f "$wkb_g/.git/arnfar-work/gd1.claim" ] && [ ! -e "$wkb_bd/gd1.claim" ]; } || bad "work-board claim: with GIT_DIR set to another repo the claim must still go to the board of the repo argument (p5 is held in the other repo only): $(wkb_say)"
  # 500 paths against a claim of 500 paths: one awk run, so the lock is held for a moment and not for 18 seconds
  wkb_pa=(); wkb_pb=(); wkb_i=1
  while [ "$wkb_i" -le 500 ]; do wkb_pa[${#wkb_pa[@]}]="t/a$wkb_i/f.ts"; wkb_pb[${#wkb_pb[@]}]="t/b$wkb_i/f.ts"; wkb_i=$((wkb_i + 1)); done
  wkb_r="$wkb_g"
  wkb_board claim "$wkb_g" big1 "${wkb_pa[@]}"; [ "$wkb_rc" = 0 ] || bad "work-board claim: a claim of 500 paths must be written: $(wkb_say | cut -c1-300)"
  wkb_i=$SECONDS
  wkb_board claim "$wkb_g" big2 "${wkb_pb[@]}"; wkb_x="$wkb_rc"
  wkb_board overlap "$wkb_g" "${wkb_pb[@]}" t/a250/f.ts
  wkb_i=$((SECONDS - wkb_i))
  { [ "$wkb_x" = 0 ] && [ "$wkb_rc" = 5 ] && [ "$(printf '%s\n' "$wkb_o" | grep -c '^OVERLAP ')" = 501 ] && wkb_has '^OVERLAP big1 session=- branch=-: t/a250/f.ts ~ t/a250/f.ts$'; } || bad "work-board overlap: 501 paths against two claims of 500 must give 501 OVERLAP lines (500 with the claim of the same paths, 1 with the other): $(printf '%s' "$wkb_o" | grep -c '^OVERLAP ') lines, exit $wkb_rc, claim exit $wkb_x"
  [ "$wkb_i" -le 8 ] || bad "work-board: a claim of 500 paths against 500 and an overlap test of 501 against 1,000 took $wkb_i seconds (wanted a few: the test runs under the lock, which a waiter breaks after 60)"
  wkb_r="$wkb_d/r 1"
else bad "work-board check: the second scratch repo could not be made"; fi
# the lock: an old one is broken, a live one makes the claim wait, and it is given back
mkdir "$wkb_bd/.lock" && touch -t 202001010000 "$wkb_bd/.lock"
wkb_board claim "$wkb_r" seven p7; { [ "$wkb_rc" = 0 ] && [ -f "$wkb_bd/seven.claim" ] && [ ! -e "$wkb_bd/.lock" ]; } || bad "work-board claim: a lock older than 60 seconds must be broken, and no lock is left: $(wkb_say)"
mkdir "$wkb_bd/.lock"
bash "$wkb_b" claim "$wkb_r" eight p8 >/dev/null 2>&1 &
wkb_x=$!
sleep 0.3
[ ! -e "$wkb_bd/eight.claim" ] || bad "work-board claim: while another session holds the lock the claim must wait, not write"
rmdir "$wkb_bd/.lock"; wait "$wkb_x"
{ [ -f "$wkb_bd/eight.claim" ] && [ ! -e "$wkb_bd/.lock" ]; } || bad "work-board claim: when the lock is free the waiting claim must be written and the lock given back"
# start: when git cannot add the worktree, the claim that start wrote is released
git -C "$wkb_r" branch work dev
wkb_tree start "$wkb_r" w9 dev p9
{ [ "$wkb_rc" = 1 ] && [ ! -e "$wkb_bd/w9.claim" ] && [ ! -e "$wkb_r-worktrees/work-w9" ]; } || bad "work-tree start: when git worktree add fails the claim must be released, exit 1: $(wkb_say)"

# ---- work in a worktree of its own ----
wkb_r="$wkb_d/r 2"; wkb_bd="$wkb_r/.git/arnfar-work"
wkb_repo "$wkb_r" || bad "work-tree check: the scratch repo could not be made"
# dev is one commit ahead of main, so a work that starts from the checked out branch and not from its target is seen
{ git -C "$wkb_r" checkout -q dev && echo d > "$wkb_r/dev.txt" && wkb_git -C "$wkb_r" add -A && wkb_git -C "$wkb_r" commit -qm "dev only" && git -C "$wkb_r" checkout -q main; } || bad "work-tree check: the commit on dev could not be made"
# the main checkout holds changes of its own: start needs no clean checkout, and no command may touch them
echo mine >> "$wkb_r/notes.txt"; echo u > "$wkb_r/untracked.txt"
wkb_st="$(git -C "$wkb_r" status --porcelain)"; wkb_dev="$(wkb_tip dev)"
wkb_tree start "$wkb_r" w1 nope src/
{ [ "$wkb_rc" = 1 ] && [ ! -e "$wkb_bd/w1.claim" ] && [ ! -e "$wkb_r-worktrees" ]; } || bad "work-tree start: a target that is not a local branch must be refused with exit 1, no claim, no worktree: $(wkb_say)"
wkb_start "$wkb_r" w1 dev --title "work one" --session alpha src/; wkb_w1="$wkb_o"
{ [ "$wkb_rc" = 0 ] && [ "$wkb_w1" = "$wkb_r-worktrees/work-w1" ] && [ -f "$wkb_w1/dev.txt" ] && [ "$(wkb_tip work/w1)" = "$wkb_dev" ] && [ "$(wkb_tip main)" != "$wkb_dev" ] && [ "$(git -C "$wkb_w1" symbolic-ref --short HEAD)" = work/w1 ]; } || bad "work-tree start: it must print only the worktree path, a sibling folder <repo>-worktrees/work-<id>, on a new branch work/<id> at the tip of the target: $(wkb_say)"
[ "$(wkb_file w1)" = "id=w1|title=work one|session=alpha|session_id=sess-1|branch=work/w1|worktree=$wkb_w1|base=dev|started=N|path=src/|" ] || bad "work-tree start: the claim must name the title, session, branch, worktree, base and paths: $(wkb_file w1)"
{ [ "$(git -C "$wkb_r" symbolic-ref --short HEAD)" = main ] && [ "$(git -C "$wkb_r" status --porcelain)" = "$wkb_st" ]; } || bad "work-tree start: the branch and the changed files of the main checkout must stay as they were"
wkb_board list "$wkb_w1" --brief; wkb_has '^CLAIM w1 state=active session=alpha branch=work/w1 ' || bad "work-board list: with a worktree as the repo argument it must read the board of the repo, and the claim of a started work is active: $(wkb_say)"
# start with an overlap: exit 5, no worktree, no branch, no claim; --overlap-ok starts
wkb_tree start "$wkb_r" w2 dev src/a.ts
{ [ "$wkb_rc" = 5 ] && wkb_has '^OVERLAP w1 session=alpha branch=work/w1: src/a.ts ~ src/$' && [ ! -e "$wkb_r-worktrees/work-w2" ] && [ -z "$(wkb_tip work/w2)" ] && [ ! -e "$wkb_bd/w2.claim" ]; } || bad "work-tree start: an overlap must exit 5 after the OVERLAP line and create no worktree, no branch and no claim: $(wkb_say)"
wkb_start "$wkb_r" w2 dev --overlap-ok src/a.ts docs/; wkb_w2="$wkb_o"
{ [ "$wkb_rc" = 0 ] && [ -d "$wkb_w2" ] && [ -f "$wkb_bd/w2.claim" ]; } || bad "work-tree start --overlap-ok: the work must start although its paths overlap: $(wkb_say)"
# sync: a change outside the claim is exit 3 and commits nothing; then it commits
echo b > "$wkb_w1/src/b.ts"; echo o > "$wkb_w1/other.txt"
wkb_tree sync "$wkb_r" w1 "add b"
{ [ "$wkb_rc" = 3 ] && wkb_has '^OUTSIDE other.txt$' && ! wkb_has '^OUTSIDE src/b.ts$' && [ "$(wkb_tip work/w1)" = "$wkb_dev" ]; } || bad "work-tree sync: a changed path outside the claim must print OUTSIDE <path>, exit 3 and commit nothing: $(wkb_say)"
rm -f "$wkb_w1/other.txt"
wkb_tree sync "$wkb_r" w1 "add b"
{ [ "$wkb_rc" = 0 ] && [ "$wkb_o" = "in sync with dev" ] && [ "$(git -C "$wkb_r" log -1 --format=%s work/w1)" = "add b" ] && [ -z "$(git -C "$wkb_w1" status --porcelain)" ] && [ "$(git -C "$wkb_r" rev-list --count dev..work/w1)" = 1 ]; } || bad "work-tree sync: it must commit what is uncommitted with the message and print 'in sync with <target>' when the target did not move: $(wkb_say)"
# integrate: uncommitted work is exit 6
echo y >> "$wkb_w2/docs/x.md"
wkb_tree integrate "$wkb_r" w2
{ [ "$wkb_rc" = 6 ] && wkb_has 'run sync, then verify, then integrate' && [ "$(wkb_tip dev)" = "$wkb_dev" ]; } || bad "work-tree integrate: uncommitted work must exit 6 with 'run sync, then verify, then integrate': $(wkb_say)"
# sync marks the claim as alive. A claim that went stale while another active claim holds its path: exit 5, the
# OVERLAP line, nothing committed; the person's answer (--overlap-ok) brings it back
touch -t 202001010000 "$wkb_bd/w2.claim"
wkb_tree sync "$wkb_r" w2 "change x"
{ [ "$wkb_rc" = 5 ] && wkb_has '^OVERLAP w1 session=alpha branch=work/w1: src/a.ts ~ src/$' && wkb_has 'went stale' && [ "$(wkb_tip work/w2)" = "$wkb_dev" ] && [ -n "$(git -C "$wkb_w2" status --porcelain)" ]; } || bad "work-tree sync: a claim that went stale while another claim holds its path must give the OVERLAP line and exit 5, and commit nothing: $(wkb_say)"
wkb_board claim "$wkb_r" w2 --overlap-ok; [ "$wkb_rc" = 0 ] || bad "work-board claim: --overlap-ok must bring the stale claim of a started work back: $(wkb_say)"
wkb_tree sync "$wkb_r" w2 "change x"; [ "$wkb_o" = "in sync with dev" ] || bad "work-tree sync: the second work must commit and be in sync: $(wkb_say)"
# integrate when no worktree has the target checked out: fast-forward, then worktree, branch and claim are gone
wkb_x="$(wkb_tip work/w1)"
wkb_tree integrate "$wkb_r" w1
{ [ "$wkb_rc" = 0 ] && [ "$wkb_o" = "merged work/w1 into dev at $(git -C "$wkb_r" rev-parse --short "$wkb_x")" ] && [ "$(wkb_tip dev)" = "$wkb_x" ]; } || bad "work-tree integrate: the target that no worktree has checked out must be fast-forwarded to work/<id>, with the line 'merged work/<id> into <target> at <short sha>': $(wkb_say)"
{ [ ! -e "$wkb_w1" ] && [ -z "$(wkb_tip work/w1)" ] && [ ! -e "$wkb_bd/w1.claim" ]; } || bad "work-tree integrate: the worktree, the merged branch and the claim must be removed"
{ [ "$(git -C "$wkb_r" symbolic-ref --short HEAD)" = main ] && [ "$(git -C "$wkb_r" status --porcelain)" = "$wkb_st" ]; } || bad "work-tree integrate: the main checkout on another branch must stay as it was"
# two integrates in a row: the second work gets exit 6 until it syncs, and sync counts the new commits
wkb_tree integrate "$wkb_r" w2
{ [ "$wkb_rc" = 6 ] && wkb_has 'run sync, then verify, then integrate' && [ "$(wkb_tip dev)" = "$wkb_x" ] && [ -d "$wkb_w2" ] && [ -f "$wkb_bd/w2.claim" ]; } || bad "work-tree integrate: after the target moved the next work must get exit 6 and nothing may change: $(wkb_say)"
wkb_tree sync "$wkb_r" w2 "again"
{ [ "$wkb_rc" = 0 ] && [ "$wkb_o" = "merged dev: 1 new commits" ] && [ -f "$wkb_w2/src/b.ts" ]; } || bad "work-tree sync: after the target moved it must merge it and print 'merged <target>: <n> new commits': $(wkb_say)"
# that merge commit lands on the target: its subject starts with "Merge ", which the version script skips
[ "$(git -C "$wkb_r" log -1 --format=%s work/w2)" = "Merge branch 'dev' into work/w2" ] || bad "work-tree sync: the merge commit must have the subject \"Merge branch '<target>' into work/<id>\" (skills/github-flow/scripts/next-version.sh skips subjects that start with 'Merge ' and lists any other as malformed); it is: $(git -C "$wkb_r" log -1 --format=%s work/w2)"
# integrate when the main checkout has the target checked out: its files follow, its own changes stay
git -C "$wkb_r" checkout -q dev; wkb_st="$(git -C "$wkb_r" status --porcelain)"; wkb_x="$(wkb_tip work/w2)"
wkb_tree integrate "$wkb_r" w2
{ [ "$wkb_rc" = 0 ] && [ "$wkb_o" = "merged work/w2 into dev at $(git -C "$wkb_r" rev-parse --short "$wkb_x")" ] && [ "$(wkb_tip dev)" = "$wkb_x" ] && grep -qx y "$wkb_r/docs/x.md" && [ "$(git -C "$wkb_r" status --porcelain)" = "$wkb_st" ]; } || bad "work-tree integrate: a target that is checked out in the main checkout must be fast-forwarded there, the files follow and the changes of that checkout stay: $(wkb_say)"
{ [ ! -e "$wkb_w2" ] && [ -z "$(wkb_tip work/w2)" ] && [ ! -e "$wkb_bd/w2.claim" ]; } || bad "work-tree integrate: after a fast-forward in the main checkout the worktree, the branch and the claim must be removed"
# a conflict: sync exits 4 with CONFLICT lines, the merge is taken back and the commit stays
wkb_start "$wkb_r" w3 dev; wkb_w3="$wkb_o"   # no path: nothing is held, and sync does not test the paths
wkb_start "$wkb_r" w4 dev --overlap-ok src/a.ts; wkb_w4="$wkb_o"
echo three > "$wkb_w3/src/a.ts"; echo four > "$wkb_w4/src/a.ts"
wkb_tree sync "$wkb_r" w3 three; { [ "$wkb_rc" = 0 ] && grep -q "^started=" "$wkb_bd/w3.claim" && ! grep -q "^path=" "$wkb_bd/w3.claim"; } || bad "work-tree sync: a claim with no paths must skip the test of the paths and commit: $(wkb_say)"
{ wkb_has "names no path" && wkb_has '^   M src/a\.ts$'; } || bad "work-tree sync: with a claim that names no path, the files that go into the commit must be listed (on stderr) first: $(wkb_say)"
wkb_tree integrate "$wkb_r" w3
{ [ "$wkb_rc" = 0 ] && grep -qx three "$wkb_r/src/a.ts"; } || bad "work-tree integrate: the third work must be merged: $(wkb_say)"
wkb_tree sync "$wkb_r" w4 four
{ [ "$wkb_rc" = 4 ] && wkb_has '^CONFLICT src/a.ts$'; } || bad "work-tree sync: a merge conflict must print CONFLICT <path> and exit 4: $(wkb_say)"
{ [ "$(git -C "$wkb_r" log -1 --format=%s work/w4)" = four ] && grep -qx four "$wkb_w4/src/a.ts" && [ -z "$(git -C "$wkb_w4" status --porcelain)" ] && ! git -C "$wkb_w4" rev-parse -q --verify MERGE_HEAD >/dev/null 2>&1; } || bad "work-tree sync: after a conflict the merge must be taken back and the commit of the work must stay (nothing lost)"
wkb_tree integrate "$wkb_r" w4; [ "$wkb_rc" = 6 ] || bad "work-tree integrate: a work in conflict with its target must get exit 6: $(wkb_say)"
# the session resolves it by hand; sync refuses while that merge is open, then says in sync, and integrate merges
wkb_git -C "$wkb_w4" merge -q dev >/dev/null 2>&1
wkb_tree sync "$wkb_r" w4 x; { [ "$wkb_rc" = 1 ] && wkb_has 'merge is in progress'; } || bad "work-tree sync: while a merge is open in the worktree it must refuse with exit 1: $(wkb_say)"
echo both > "$wkb_w4/src/a.ts"; wkb_git -C "$wkb_w4" add -A; wkb_git -C "$wkb_w4" commit -qm resolved
wkb_tree sync "$wkb_r" w4 x; [ "$wkb_o" = "in sync with dev" ] || bad "work-tree sync: after the conflict was resolved by hand it must say in sync: $(wkb_say)"
wkb_tree integrate "$wkb_r" w4; { [ "$wkb_rc" = 0 ] && grep -qx both "$wkb_r/src/a.ts"; } || bad "work-tree integrate: the resolved work must be merged: $(wkb_say)"
# nothing to merge is exit 1; a fast-forward that git refuses is exit 1 with git's message and changes nothing
wkb_start "$wkb_r" w5 dev notes.txt; wkb_w5="$wkb_o"
wkb_tree integrate "$wkb_r" w5; { [ "$wkb_rc" = 1 ] && wkb_has 'nothing to merge'; } || bad "work-tree integrate: a work with no commit must be refused with exit 1: $(wkb_say)"
echo theirs >> "$wkb_w5/notes.txt"; wkb_tree sync "$wkb_r" w5 notes; wkb_x="$(wkb_tip dev)"
wkb_tree integrate "$wkb_r" w5
{ [ "$wkb_rc" = 1 ] && wkb_has 'notes\.txt' && wkb_has 'git refused' && [ "$(wkb_tip dev)" = "$wkb_x" ] && [ -d "$wkb_w5" ] && [ -f "$wkb_bd/w5.claim" ] && [ -n "$(wkb_tip work/w5)" ] && [ "$(git -C "$wkb_r" status --porcelain)" = "$wkb_st" ] && [ ! -e "$wkb_bd/.lock" ]; } || bad "work-tree integrate: when git refuses the fast-forward (the checkout holds a change to the same file) it must exit 1 with git's message, change nothing and give the lock back: $(wkb_say)"
# what the session committed by itself counts for the test of the claim
wkb_start "$wkb_r" w6 main p6/; wkb_w6="$wkb_o"
echo s > "$wkb_w6/stray.txt"; wkb_git -C "$wkb_w6" add -A; wkb_git -C "$wkb_w6" commit -qm own
wkb_tree sync "$wkb_r" w6 m; { [ "$wkb_rc" = 3 ] && wkb_has '^OUTSIDE stray.txt$'; } || bad "work-tree sync: a file outside the claim that the session committed by itself must give exit 3: $(wkb_say)"
git -C "$wkb_w6" reset -q --hard HEAD~1; mkdir -p "$wkb_w6/p6"; echo p > "$wkb_w6/p6/f"
# sync marks the claim as alive: one that went stale and whose paths nobody else holds is active again
touch -t 202001010000 "$wkb_bd/w6.claim"
wkb_board list "$wkb_r" --brief; wkb_has '^CLAIM w6 state=stale ' || bad "work-tree check: the claim w6 dated 2020 must be stale before sync: $(wkb_say)"
wkb_tree sync "$wkb_r" w6 p6; [ "$wkb_rc" = 0 ] || bad "work-tree sync: a file inside a claimed folder must be committed: $(wkb_say)"
wkb_board list "$wkb_r" --brief; wkb_has '^CLAIM w6 state=active ' || bad "work-tree sync: it must mark the claim as alive (a claim dated 2020 must be active after sync): $(wkb_say)"
# integrate never merges main, master, prod, production, staging or release/*: exit 1 and the two commands for a person
wkb_x="$(wkb_tip main)"
for wkb_n in main master prod production staging release/1.2 Main MASTER Release/9; do
  sed "s|^base=.*|base=$wkb_n|" "$wkb_bd/w6.claim" > "$wkb_d/x" && mv "$wkb_d/x" "$wkb_bd/w6.claim"
  wkb_tree integrate "$wkb_r" w6
  { [ "$wkb_rc" = 1 ] && wkb_has "^  git switch $wkb_n\$" && wkb_has '^  git merge --ff-only work/w6$'; } || bad "work-tree integrate: the target $wkb_n must be refused with exit 1 and the two git commands a person runs: $(wkb_say)"
done
{ [ "$(wkb_tip main)" = "$wkb_x" ] && [ -d "$wkb_w6" ] && [ -n "$(wkb_tip work/w6)" ] && [ -f "$wkb_bd/w6.claim" ]; } || bad "work-tree integrate: a refused target must leave the target, the worktree, the branch and the claim as they were"
# another spelling of main (a disk that ignores case reads MAIN as main) and a symbolic ref to main are no targets:
# start refuses them, integrate refuses a claim whose base was edited to one, and main never moves
wkb_tree start "$wkb_r" w7 MAIN p7/
{ [ "$wkb_rc" = 1 ] && [ ! -e "$wkb_bd/w7.claim" ] && [ ! -e "$wkb_r-worktrees/work-w7" ] && [ -z "$(wkb_tip work/w7)" ]; } || bad "work-tree start: the target MAIN (another spelling of main where the disk ignores case) must be refused with exit 1, no claim, no worktree: $(wkb_say)"
git -C "$wkb_r" symbolic-ref refs/heads/int refs/heads/main
wkb_tree start "$wkb_r" w8 int p8/
{ [ "$wkb_rc" = 1 ] && [ ! -e "$wkb_bd/w8.claim" ] && [ ! -e "$wkb_r-worktrees/work-w8" ]; } || bad "work-tree start: a target that is a symbolic ref to main must be refused with exit 1, no claim, no worktree: $(wkb_say)"
for wkb_n in int MAIN mAiN; do
  sed "s|^base=.*|base=$wkb_n|" "$wkb_bd/w6.claim" > "$wkb_d/x" && mv "$wkb_d/x" "$wkb_bd/w6.claim"
  wkb_tree integrate "$wkb_r" w6
  { [ "$wkb_rc" = 1 ] && [ "$(wkb_tip main)" = "$wkb_x" ] && [ -d "$wkb_w6" ] && [ -n "$(wkb_tip work/w6)" ] && [ -f "$wkb_bd/w6.claim" ]; } || bad "work-tree integrate: a claim whose base is '$wkb_n' (a symbolic ref to main, or another spelling of it) must be refused with exit 1 and main must not move: $(wkb_say), main $(wkb_tip main)"
done
git -C "$wkb_r" symbolic-ref -d refs/heads/int

# ---- work that arrives after the merge, the lock of integrate, the files git ignores ----
wkb_r="$wkb_d/r3"; wkb_bd="$wkb_r/.git/arnfar-work"
{ wkb_repo "$wkb_r" && git -C "$wkb_r" checkout -q dev && echo .env > "$wkb_r/.gitignore" && wkb_git -C "$wkb_r" add -A && wkb_git -C "$wkb_r" commit -qm ignore; } || bad "work-tree check: the third scratch repo could not be made"
wkb_start "$wkb_r" l1 dev src/; wkb_l1="$wkb_o"
echo first >> "$wkb_l1/src/a.ts"; echo KEY=1 > "$wkb_l1/.env"
wkb_tree sync "$wkb_r" l1 first; [ "$wkb_o" = "in sync with dev" ] || bad "work-tree sync: the work of the third repo must commit: $(wkb_say)"
# a post-merge hook stands in for a session that commits in the worktree while integrate runs: the commit lands on
# work/l1 after the tip was read. It must be in a branch afterwards.
git -C "$wkb_r" config --unset core.hooksPath; mkdir -p "$wkb_r/.git/hooks"
printf '#!/bin/sh\nunset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE\necho late >> "%s/src/a.ts"\ngit -C "%s" -c user.name=t -c user.email=t@example.com -c commit.gpgsign=false commit -q -am late\n' "$wkb_l1" "$wkb_l1" > "$wkb_r/.git/hooks/post-merge"
chmod +x "$wkb_r/.git/hooks/post-merge"
wkb_x="$(wkb_tip work/l1)"
wkb_tree integrate "$wkb_r" l1
rm -f "$wkb_r/.git/hooks/post-merge"; git -C "$wkb_r" config core.hooksPath /dev/null
{ [ "$wkb_rc" = 0 ] && wkb_has "^merged work/l1 into dev at $(git -C "$wkb_r" rev-parse --short "$wkb_x")\$" && [ "$(wkb_tip dev)" = "$wkb_x" ]; } || bad "work-tree integrate: the work that was synced must be merged also when a commit lands after it: $(wkb_say)"
{ [ "$(git -C "$wkb_r" log -1 --format=%s work/l1 2>/dev/null)" = late ] && [ -d "$wkb_l1" ] && [ -f "$wkb_bd/l1.claim" ] && [ -f "$wkb_l1/.env" ]; } || bad "work-tree integrate: a commit that landed on work/<id> after the merge must not be lost: the branch (with that commit), the worktree and the claim must stay: $(wkb_say); branch tip: $(git -C "$wkb_r" log -1 --format=%s work/l1 2>&1)"
# the rest: sync, then integrate, which waits for the lock of the board and names the ignored files it deletes
wkb_tree sync "$wkb_r" l1 x; [ "$wkb_o" = "in sync with dev" ] || bad "work-tree sync: after a late commit the work must be in sync with its target: $(wkb_say)"
mkdir "$wkb_bd/.lock"; wkb_x="$(wkb_tip dev)"
CLAUDE_CODE_SESSION_ID="$wkb_sid" bash "$wkb_t" integrate "$wkb_r" l1 > "$wkb_d/int.out" 2>&1 &
wkb_i=$!
sleep 0.5
[ "$(wkb_tip dev)" = "$wkb_x" ] || bad "work-tree integrate: while another session holds the lock of the board the target must not move (the test and the fast-forward are one step under the lock)"
rmdir "$wkb_bd/.lock"; wait "$wkb_i"; wkb_rc=$?; wkb_o="$(cat "$wkb_d/int.out")"
{ [ "$wkb_rc" = 0 ] && [ "$(git -C "$wkb_r" log -1 --format=%s dev)" = late ] && [ ! -e "$wkb_l1" ] && [ -z "$(wkb_tip work/l1)" ] && [ ! -e "$wkb_bd/l1.claim" ] && [ ! -e "$wkb_bd/.lock" ]; } || bad "work-tree integrate: when the lock is free the late commit must be merged and the worktree, the branch and the claim removed: $(wkb_say)"
{ wkb_has 'deletes these files that git ignores' && wkb_has '^  \.env$'; } || bad "work-tree integrate: the files git ignores in the worktree (.env) must be named before the worktree is removed: $(wkb_say)"
# the words the tool must never hold outside its comments: a forced git command, a forced refspec, a push
wkb_x="$(grep -v '^ *#' "$wkb_t" | grep -nE -e '--force|[+]refs/|push| -D |git[^|;&]* -f( |$)' | head -3)"
[ -z "$wkb_x" ] || bad "tools/work-tree.sh holds a forced git command, a forced refspec or a push outside its comments (it never pushes, never forces, never deletes unmerged work): $wkb_x"
# the merged branch is deleted with the commit it must still be: no case can hit the moment between the look at the
# worktree and the removal, so the text is held
grep -qF 'update-ref -d "refs/heads/$branch" "$sha"' "$wkb_t" || bad "tools/work-tree.sh integrate must delete the merged branch with its expected commit (git update-ref -d <ref> <sha>), so a branch that moved after the merge is left"
}
wkb_tmp="$(mktemp -d 2>/dev/null)"
if [ -n "$wkb_tmp" ] && [ -d "$wkb_tmp" ] && wkb_d="$(cd "$wkb_tmp" && pwd -P)" && [ -n "$wkb_d" ]; then
  wkb_cases
  rm -rf "$wkb_tmp"
else
  bad "work-board check: mktemp -d gave no folder, so no case ran"
fi
