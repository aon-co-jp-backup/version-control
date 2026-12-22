#!/usr/bin/env bash
# Diagnose clone state. Apply only safe, ordinary Git operations.
# Default is read-only; --apply fast-forwards clean behind-only clones and pushes clean ahead-only commits.
# Dirty/untracked, diverged, detached, excluded or unsafe repositories are reported MANUAL and preserved.
set -uo pipefail
apply=0
if [ "${1:-}" = "--apply" ]; then apply=1; shift; fi
[ $# -ge 1 ] || { echo "usage: $0 [--apply] ROOT..." >&2; exit 2; }
here=$(cd "$(dirname "$0")" && pwd)
skip=" ${VC_NO_SYNC:-} "
[ -f "$here/no-sync.txt" ] && skip="$skip $(grep -v '^#' "$here/no-sync.txt" | tr '\n' ' ') "
n_up=0; n_pub=0; n_man=0; n_ok=0; n_would=0; n_would_push=0
for root in "$@"; do
  for d in "$root"/*/; do
    d=${d%/}; [ -e "$d/.git" ] || continue
    name=$(basename "$d")
    case "$skip" in *" $name "*) echo "MANUAL $d: excluded by no-sync"; n_man=$((n_man+1)); continue;; esac
    g() { git -C "$d" "$@"; }
    if [ -e "$d/.git/MERGE_HEAD" ] || [ -d "$d/.git/rebase-merge" ] || [ -d "$d/.git/rebase-apply" ]; then echo "MANUAL $d: merge/rebase in progress"; n_man=$((n_man+1)); continue; fi
    branch=$(g symbolic-ref --quiet --short HEAD 2>/dev/null) || { echo "MANUAL $d: detached HEAD"; n_man=$((n_man+1)); continue; }
    upstream=$(g rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null) || { echo "MANUAL $d: no upstream"; n_man=$((n_man+1)); continue; }
    case "$upstream" in */*) push_remote=${upstream%%/*}; push_branch=${upstream#*/};; *) echo "MANUAL $d: invalid upstream"; n_man=$((n_man+1)); continue;; esac
    timeout 120 git -C "$d" fetch --quiet 2>/dev/null || { echo "MANUAL $d: git fetch failed"; n_man=$((n_man+1)); continue; }
    read -r ahead behind < <(g rev-list --left-right --count 'HEAD...@{u}')
    dirty=$(g status --porcelain --untracked-files=all)
    dirty_count=0
    if [ -n "$dirty" ]; then dirty_count=$(printf '%s\n' "$dirty" | wc -l | tr -d ' '); fi
    echo "DIAG $d branch=$branch ahead=$ahead behind=$behind dirty=$dirty_count"
    if [ "$dirty_count" != 0 ]; then echo "MANUAL $d: tracked or untracked changes; preserved"; n_man=$((n_man+1)); continue; fi
    if [ "$ahead" != 0 ] && [ "$behind" != 0 ]; then echo "MANUAL $d: diverged (behind $behind, ahead $ahead); preserved"; n_man=$((n_man+1)); continue; fi
    if [ "$ahead" != 0 ]; then
      if [ $apply = 0 ]; then echo "WOULD-PUSH $d (ahead $ahead)"; n_would_push=$((n_would_push+1)); continue; fi
      if g push --quiet "$push_remote" "HEAD:refs/heads/$push_branch"; then echo "PUBLISHED $d (+$ahead commits; normal push)"; n_pub=$((n_pub+1))
      else echo "MANUAL $d: normal git push failed; local commits preserved"; n_man=$((n_man+1)); fi
      continue
    fi
    if [ "$behind" = 0 ]; then echo "UPTODATE $d"; n_ok=$((n_ok+1)); continue; fi
    if [ $apply = 0 ]; then echo "WOULD-UPDATE $d (+$behind commits)"; n_would=$((n_would+1)); continue; fi
    if g merge --ff-only --quiet '@{u}' >/dev/null 2>&1; then echo "UPDATED $d (+$behind commits; fast-forward)"; n_up=$((n_up+1))
    else echo "MANUAL $d: fast-forward failed; working tree preserved"; n_man=$((n_man+1)); fi
  done
done
echo "SUMMARY updated=$n_up published=$n_pub would_update=$n_would would_push=$n_would_push uptodate=$n_ok manual=$n_man apply=$apply"
