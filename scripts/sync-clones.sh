#!/usr/bin/env bash
# クローンの自動追従(ff-only だけ)。VPS 上、または手元で動かす。ビルドはしない。
# 使い方: sync-clones.sh [--apply] ROOT...   (既定は dry-run=何も変えない。--apply で fast-forward する)
# 環境変数: VC_NO_SYNC="名前 名前" … 触らないリポジトリ(書き換え済みなど)。scripts/no-sync.txt(1行1名前)も読む。
# 出力: 1クローン1行。 UPTODATE / WOULD-UPDATE / UPDATED / MANUAL <理由>
#   MANUAL = 要人手(未コミット・分岐=ahead>0かつbehind>0・upstream無し・detached・書き換え済み指定・ff失敗)。決して触らない。
# 禁止: reset / force push / pull --rebase / merge(非ff) / stash / checkout。使うのは fetch と merge --ff-only だけ。
set -uo pipefail
apply=0; [ "${1:-}" = "--apply" ] && { apply=1; shift; }
[ $# -ge 1 ] || { echo "usage: $0 [--apply] ROOT..." >&2; exit 2; }
here=$(cd "$(dirname "$0")" && pwd)
skip=" ${VC_NO_SYNC:-} "
[ -f "$here/no-sync.txt" ] && skip="$skip $(grep -v '^#' "$here/no-sync.txt" | tr '\n' ' ') "
n_up=0; n_man=0; n_ok=0; n_would=0
for root in "$@"; do
  for d in "$root"/*/; do
    d=${d%/}; [ -e "$d/.git" ] || continue
    name=$(basename "$d")
    case "$skip" in *" $name "*) echo "MANUAL $d: 書き換え済み/自動追従の対象外(no-sync)"; n_man=$((n_man+1)); continue;; esac
    g() { git -C "$d" "$@"; }
    if [ -e "$d/.git/MERGE_HEAD" ] || [ -d "$d/.git/rebase-merge" ] || [ -d "$d/.git/rebase-apply" ]; then echo "MANUAL $d: merge/rebase の途中"; n_man=$((n_man+1)); continue; fi
    g symbolic-ref -q HEAD >/dev/null || { echo "MANUAL $d: detached HEAD"; n_man=$((n_man+1)); continue; }
    g rev-parse -q --verify '@{u}' >/dev/null || { echo "MANUAL $d: upstream が無い"; n_man=$((n_man+1)); continue; }
    timeout 120 git -C "$d" fetch --quiet 2>/dev/null || { echo "MANUAL $d: git fetch に失敗"; n_man=$((n_man+1)); continue; }
    read -r ahead behind < <(g rev-list --left-right --count 'HEAD...@{u}')
    if [ "$behind" = 0 ]; then echo "UPTODATE $d (ahead $ahead)"; n_ok=$((n_ok+1)); continue; fi
    if [ "$ahead" != 0 ]; then echo "MANUAL $d: 分岐(behind $behind, ahead $ahead)。履歴が書き換わった可能性。触らない"; n_man=$((n_man+1)); continue; fi
    if [ -n "$(g status --porcelain --untracked-files=no)" ]; then echo "MANUAL $d: 未コミットの変更あり(behind $behind)。触らない"; n_man=$((n_man+1)); continue; fi
    if [ $apply = 0 ]; then echo "WOULD-UPDATE $d (behind $behind)"; n_would=$((n_would+1)); continue; fi
    if g merge --ff-only --quiet '@{u}' >/dev/null 2>&1; then echo "UPDATED $d (+$behind commits, fast-forward)"; n_up=$((n_up+1))
    else echo "MANUAL $d: fast-forward に失敗(未追跡ファイルの衝突など)。触らない"; n_man=$((n_man+1)); fi
  done
done
echo "SUMMARY updated=$n_up would=$n_would uptodate=$n_ok manual=$n_man apply=$apply"
