#!/usr/bin/env bash
# version-control --fix --apply から呼ばれる。GitHub の main を新規 clone した作業コピーでだけ直す(手元の作業ツリーには触れない)。
# 使い方: remediate.sh <repo名> <origin URL> <ロックのあるサブディレクトリ(. 可)> <crate> <mitigate|bump> [bump先の版] [--push]
# 流れ: clone → 修正(patch 追加 / cargo update --precise) → 勧告の対象が lock から消えたか確認 → cargo test --no-fail-fast
#       → 小さな別コミット(push は --push のときだけ)。結果は最後に1行で出す。
# 注意: 重いビルドをするので VPS では走らせない。手元(WSL 等)で。
set -uo pipefail
repo=$1; url=$2; sub=$3; crate=$4; kind=$5; ver=${6:-}; push=${7:-}
[ "$ver" = "--push" ] && { push=--push; ver=; }
mode=${VC_MODE:-none}; [ "$push" = "--push" ] && mode=main
work="${VC_FIX_DIR:-$HOME/.vc-fix}"
[[ "$repo" =~ ^[A-Za-z0-9][A-Za-z0-9_.-]*$ && "$sub" != /* && "/$sub/" != */../* ]] || exit 2
mkdir -p "$work" || exit 2
run=$(mktemp -d "$work/run.XXXXXXXX") || exit 2
cd "$run" || exit 2
case "$repo" in
  RFastAPI) siblings="open-cpu RMojo" ;;
  version-control) siblings="RJSON" ;;
  *) siblings="" ;;
esac
for dep in $siblings; do
  git clone -q --depth 1 "https://github.com/aon-co-jp/$dep.git" "$dep" || { echo "RESULT $repo: clone失敗 $dep"; exit 2; }
done
git clone -q -- "$url" "$repo" || { echo "RESULT $repo: clone失敗"; exit 2; }
cd "$repo/$sub" || { echo "RESULT $repo: サブディレクトリ $sub が無い"; exit 2; }
lock=Cargo.lock
[ -f "$lock" ] || { echo "RESULT $repo: $sub に Cargo.lock が無い(追跡されていない)"; exit 3; }

versions=$(grep -A1 "^name = \"$crate\"\$" "$lock" | grep '^version' | sed 's/version = "\(.*\)"/\1/')
[ "$kind" = lockrefresh ] || [ -n "$versions" ] || { echo "RESULT $repo: ロックに $crate が無い(対応済み?)"; exit 0; }

case "$kind" in
  bump)
    [ -n "$ver" ] || { echo "RESULT $repo: bump先の版が未指定"; exit 2; }
    # A stale clone must not downgrade a newer release or guess among multiple versions.
    [[ "$versions" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && "$ver" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "RESULT $repo: 更新失敗 複数版または不明な版 $crate"; exit 2; }
    if [[ "$(printf '%s\n' "$versions" "$ver" | sort -V | head -1)" == "$ver" ]]; then
      echo "RESULT $repo: 変更なし ($crate $versions >= $ver)"
      exit 0
    fi
    for v in $versions; do
      cargo update -p "$crate@$v" --precise "$ver" >/dev/null 2>&1 && continue
      cargo update -p "$crate" --precise "$ver" >/dev/null 2>&1 && continue
      # 要求(Cargo.toml)が修正版を許していない(例: quick-xml 0.38 → 0.41)。要求を書き換えてから lock を更新する。
      vc=${VC_BIN:-version-control}
      for m in $(git ls-files '*Cargo.toml' | xargs grep -l "$crate" 2>/dev/null); do
        (cd "$(dirname "$m")" && "$vc" --edit-dep "$(basename "$m")" "$crate" "$ver" >/dev/null 2>&1)
      done
      cargo update -p "$crate" >/dev/null 2>&1 || { echo "RESULT $repo: 更新失敗 $crate"; exit 2; }
    done
    actual=$(awk -v c="$crate" '/^name = / {hit=($3=="\"" c "\"")} hit && /^version = / {gsub(/"/,"",$3);print $3;hit=0}' "$lock")
    if [[ ! "$actual" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ || "$(printf '%s\n' "$actual" "$ver" | sort -V | head -1)" != "$ver" ]]; then
      echo "RESULT $repo: 更新失敗 $crate $actual < $ver"
      exit 5
    fi
    msg="deps: $crate を $actual に更新(RustSec 勧告の修正版)"
    ;;
  mitigate)
    [ "$crate" = rsa ] || { echo "RESULT $repo: $crate の緩和策は未登録"; exit 2; }
    {
      printf '\n# RUSTSEC-2023-0071 (rsa Marvin Attack, 修正版なし) 回避: aon-co-jp/rsa-rs の互換実装へ差し替え。\n[patch.crates-io]\n'
      for v in $versions; do
        case "$v" in
          0.10.0-rc.18) echo 'rsa = { git = "https://github.com/aon-co-jp/rsa-rs", tag = "v0.1.0", version = "=0.10.0-rc.18" }' ;;
          0.9.10)       echo 'rsa-090 = { package = "rsa", git = "https://github.com/aon-co-jp/rsa-rs", tag = "v0.1.0", version = "=0.9.10" }' ;;
          *) echo "# 未対応の rsa 版: $v" >&2; echo "RESULT $repo: rsa $v は rsa-rs が未対応"; exit 4 ;;
        esac
      done
    } >> Cargo.toml
    cargo update -p crypto-bigint --precise 0.7.10 >/dev/null 2>&1 || true   # 無ければ新規解決で >=0.7.10 になる
    msg="deps: rsa を rsa-rs に置き換え(RUSTSEC-2023-0071)"
    ;;
  lockrefresh)
    cargo update >/tmp/vc-fix-"$repo".update.log 2>&1 || { echo "RESULT $repo: cargo update 失敗"; exit 2; }
    git diff --quiet -- "$lock" && { echo "RESULT $repo: 変更なし(互換更新はもう無い)"; exit 0; }
    msg="deps: Cargo.lock を互換範囲で更新(cargo update)"
    ;;
  *) echo "RESULT $repo: 不明な kind $kind"; exit 2 ;;
esac

# 勧告の対象が registry 由来で残っていないか
if [ "$kind" = mitigate ]; then
  left=$(awk -v c="$crate" '/^name = /{n=$3} /^source = /{if(n=="\""c"\"" && $3 ~ /registry/) print n}' "$lock" | wc -l)
  [ "$left" = 0 ] || { echo "RESULT $repo: $crate が registry 由来で残っている($left)"; exit 5; }
fi

if cargo test --locked --no-fail-fast --color never >/tmp/vc-fix-"$repo".log 2>&1; then t=PASS; else t=FAIL; fi
tot=$(awk '/^test result:/ {p+=$4; f+=$6} END {print p" pass / "f" fail"}' /tmp/vc-fix-"$repo".log)
[ "$t" = FAIL ] && ! grep -q "^test result" /tmp/vc-fix-"$repo".log && t=BUILD-ERROR
# 失敗したら、更新前(この作業コピーの変更を退避)でも失敗するか確かめる。更新のせいか元からかを区別する。
basenote=""
if [ "$t" != PASS ]; then
  if git stash -q; then
    if cargo test --no-fail-fast --color never >/tmp/vc-fix-"$repo".base.log 2>&1; then basenote="(更新前は合格=更新が原因)"; else basenote="(更新前から失敗=更新は無関係)"; fi
    git stash pop -q
  fi
fi

git add Cargo.toml "$lock"
git -c user.name="${GIT_AUTHOR_NAME:-version-control}" -c user.email="${GIT_AUTHOR_EMAIL:-version-control@localhost}" \
  commit -q -m "$msg" -m "version-control --fix による自動対応。検証: cargo test = $t ($tot)。パッチ前から失敗するテストがある場合は事前に比較すること。" \
  || { echo "RESULT $repo: 変更なし"; exit 0; }
tail_msg=" 作業コピー: $PWD"
if [ "$t" != PASS ]; then
  echo "RESULT $repo: テスト不合格のため push しない test=$t $tot $basenote$tail_msg"
elif [ "$mode" = main ]; then
  git push -q origin HEAD && echo "RESULT $repo: 修正してpush済み(test $tot)$tail_msg" || echo "RESULT $repo: push失敗$tail_msg"
elif [ "$mode" = pr ]; then
  # 強制pushはしない。既定ブランチには直接pushせず、新しい vc/ ブランチ + PR。
  br="vc/fix-$(date +%Y%m%d)-${crate//[^A-Za-z0-9_-]/_}"
  base=$(git symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null | sed 's|^origin/||'); base=${base:-main}
  if git push -q origin "HEAD:refs/heads/$br"; then
    body="version-control --fix --pr による自動対応。検証: cargo test = $t ($tot)。マージ前に差分を確認してください。

version-control"
    slug=${url#https://github.com/}; slug=${slug%.git}
    if url=$(gh pr create --repo "$slug" --base "$base" --head "$br" --title "$msg" --body "$body" 2>/tmp/vc-fix-"$repo".pr.err); then
      echo "RESULT $repo: PRを作成 $url (test $tot)$tail_msg"
    else
      echo "RESULT $repo: ブランチ $br をpush済み(PR作成失敗: gh を確認) test $tot$tail_msg"
    fi
  else
    echo "RESULT $repo: ブランチ $br のpush失敗(既存?)$tail_msg"
  fi
else
  echo "RESULT $repo: 修正をコミット済み(未push) test=$t $tot$tail_msg"
fi
