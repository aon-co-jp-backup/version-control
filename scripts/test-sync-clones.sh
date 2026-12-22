#!/usr/bin/env bash
# Unit test using temporary bare repositories.
set -eu
here=$(cd "$(dirname "$0")" && pwd); T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t
mkdir "$T/roots"; git init -q --bare -b main "$T/o.git"
git clone -q "$T/o.git" "$T/w" 2>/dev/null; cd "$T/w"; git config user.name t; git config user.email t@t
echo 1 > f; git add f; git commit -qm c1; git push -q -u origin main
for n in ff div dirty untracked skip; do git clone -q "$T/o.git" "$T/roots/$n"; done
echo 2 >> f; git commit -qam c2; git push -q origin main
( cd "$T/roots/div" && git config user.name t && git config user.email t@t && echo x > g && git add g && git commit -qm local )
( cd "$T/roots/dirty" && echo dirt >> f )
echo local > "$T/roots/untracked/new-file"
git clone -q "$T/o.git" "$T/roots/z-ahead"
( cd "$T/roots/z-ahead" && git config user.name t && git config user.email t@t && echo 3 >> f && git commit -qam c3-local )
out=$(VC_NO_SYNC="skip" bash "$here/sync-clones.sh" "$T/roots"); echo "$out"
echo "$out" | grep -q "DIAG .*/ff branch=main ahead=0 behind=1 dirty=0" || { echo FAIL diagnostics; exit 1; }
echo "$out" | grep -q "WOULD-UPDATE .*/ff " || { echo FAIL dryrun-ff; exit 1; }
echo "$out" | grep -q "WOULD-PUSH .*/z-ahead " || { echo FAIL dryrun-push; exit 1; }
[ "$(git -C "$T/roots/ff" rev-list --count HEAD)" = 1 ] || { echo FAIL dryrun-changed; exit 1; }
[ "$(git -C "$T/o.git" rev-list --count refs/heads/main)" = 2 ] || { echo FAIL dryrun-pushed; exit 1; }
out=$(VC_NO_SYNC="skip" bash "$here/sync-clones.sh" --apply "$T/roots"); echo "$out"
echo "$out" | grep -q "UPDATED .*/ff " || { echo FAIL ff; exit 1; }
echo "$out" | grep -q "PUBLISHED .*/z-ahead " || { echo FAIL push; exit 1; }
[ "$(git -C "$T/roots/ff" rev-list --count HEAD)" = 2 ] || { echo FAIL ff-not-moved; exit 1; }
[ "$(git -C "$T/o.git" rev-list --count refs/heads/main)" = 3 ] || { echo FAIL push-not-moved; exit 1; }
echo "$out" | grep -q "MANUAL .*/div: diverged" || { echo FAIL div; exit 1; }
[ "$(git -C "$T/roots/div" rev-list --count origin/main..HEAD)" = 1 ] || { echo FAIL div-touched; exit 1; }
echo "$out" | grep -q "MANUAL .*/dirty: tracked or untracked" || { echo FAIL dirty; exit 1; }
grep -q dirt "$T/roots/dirty/f" || { echo FAIL dirty-touched; exit 1; }
echo "$out" | grep -q "MANUAL .*/untracked: tracked or untracked" || { echo FAIL untracked; exit 1; }
[ -f "$T/roots/untracked/new-file" ] || { echo FAIL untracked-touched; exit 1; }
echo "$out" | grep -q "MANUAL .*/skip: excluded" || { echo FAIL skip; exit 1; }
[ "$(git -C "$T/roots/skip" rev-list --count HEAD)" = 1 ] || { echo FAIL skip-touched; exit 1; }
echo ALL_OK
