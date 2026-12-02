#!/usr/bin/env bash
# sync-clones.sh の単体試験: 一時 bare + clone で「ff可能 / 分岐 / 未コミット / 対象外 / dry-run」を確認する。
set -eu
here=$(cd "$(dirname "$0")" && pwd); T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
mkdir "$T/roots"; git init -q --bare -b main "$T/o.git"
git clone -q "$T/o.git" "$T/w" 2>/dev/null; cd "$T/w"; git checkout -q -b main 2>/dev/null || true
echo 1 > f; git add f; git commit -qm c1; git push -q origin main
for n in ff div dirty skip; do git clone -q "$T/o.git" "$T/roots/$n"; done
echo 2 >> f; git commit -qam c2; git push -q origin main   # origin が1つ進む
( cd "$T/roots/div" && echo x > g && git add g && git commit -qm local )   # 分岐
( cd "$T/roots/dirty" && echo dirt >> f )                                  # 未コミット
out=$(VC_NO_SYNC="skip" bash "$here/sync-clones.sh" "$T/roots")
echo "$out"
echo "$out" | grep -q "WOULD-UPDATE .*/ff "  || { echo FAIL dryrun-ff; exit 1; }
[ "$(git -C "$T/roots/ff" rev-list --count HEAD)" = 1 ] || { echo FAIL dryrun-changed; exit 1; }
out=$(VC_NO_SYNC="skip" bash "$here/sync-clones.sh" --apply "$T/roots"); echo "$out"
echo "$out" | grep -q "UPDATED .*/ff "        || { echo FAIL ff; exit 1; }
[ "$(git -C "$T/roots/ff" rev-list --count HEAD)" = 2 ] || { echo FAIL ff-not-moved; exit 1; }
echo "$out" | grep -q "MANUAL .*/div: 分岐"   || { echo FAIL div; exit 1; }
[ "$(git -C "$T/roots/div" rev-list --count origin/main..HEAD)" = 1 ] || { echo FAIL div-touched; exit 1; }
echo "$out" | grep -q "MANUAL .*/dirty: 未コミット" || { echo FAIL dirty; exit 1; }
grep -q dirt "$T/roots/dirty/f" || { echo FAIL dirty-touched; exit 1; }
echo "$out" | grep -q "MANUAL .*/skip: .*no-sync" || { echo FAIL skip; exit 1; }
[ "$(git -C "$T/roots/skip" rev-list --count HEAD)" = 1 ] || { echo FAIL skip-touched; exit 1; }
echo "ALL OK"
