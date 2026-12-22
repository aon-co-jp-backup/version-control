# version-control

[English / 日本語](README.md)

## 2026-12-20　依存更新の自動化

保守ツール本体の `serde_json` の下限を `1.0.157` に変更し、RustSec の 2026-0649、0650、0659 に対応しました。毎日 GitHub Actions で `Cargo.lock` を確認します。自動反映は同じ 1.0 系で版とチェックサムだけが変わり、ビルド・テスト・再照合に成功した場合に限ります。ほかの差分や履歴の競合は手動確認に回します。

GitHub の **Actions → Verify serde_json patches → Run workflow** からも実行できます。main での手動実行は条件を満たせば push します。

0.2.0 では同じロックファイル・依存・導入版の単純な下限勧告をまとめ、最も高い修正版を選びます。警告の詳細は `status.json` に残します。緊急通知はクローンの遅れの件数だけが変わっても再送しません。新しい勧告は再通知します。

`cargo test --locked` で検証できます。自動修正は毎回新しい作業コピーを使い、複数版が混在する場合は手動確認に回します。

**日本語 → English**

`aon-co-jp` の全リポジトリが、**最新のライブラリ・API・リポジトリ**を使っているかを見張る仕組みです。
`open-cuda` / `aruaru-llm` / `open-cpu` / `open-directx` 側の自動保守で足りないものは、**Claude Code に貼り付けるメッセージ**にして、**メールと LINE** で知らせます。

- 運用画面: https://easy-web.tokyo/version-control/
- デモ(サンプルデータ): https://easy-web.tokyo/version-control/demo/
- ライセンス: MIT

## 何を見るか

| 対象 | 方法 |
| --- | --- |
| Rust(`Cargo.toml`) | crates.io の最新安定版と比較(`[dependencies]`・dev/build・`[workspace.dependencies]`・`target.*`) |
| JavaScript(`package.json`) | npm の最新版と比較 |
| PHP(`composer.json`) | packagist の最新安定版と比較 |
| クローン本体 | `git fetch` して origin より遅れている/履歴が分岐していないか |

- `path`・`git` 依存、`workspace:`、`*` などレジストリで比較できないものは対象外です。
- `^1.2`・`1.2` のような範囲指定は、互換のある新版を既に許しているので**メジャー更新(0.x はマイナー更新)だけ**を「遅れ」とみなします。`~` はマイナー、`=` は完全一致で判定します。
- 外部から取得した JSON は `rjson` の `parse_secure`(サイズ・深さ・重複キーの上限つき)で読みます。

## 誰が対応するか(振り分け)

1. **メジャー更新・クローンの遅れ/分岐・マニフェストの読み取り失敗** → 常に **Claude へ**。
2. **マイナー/パッチ更新(`~`・`=` 指定のみ)** → 自動保守(`aruaru-llm` / `open-cuda` / `open-cpu` / `open-directx`)のどれかが**稼働していれば**そちらに任せ、**どれも応答しなければ Claude へ**。

稼働の判定は、設定の `health_url` への GET です(空欄は「未稼働」扱い)。**version-control 自身は依存を書き換えず、`git pull` もしません**(通知するだけ)。

## 通知

同じ内容は 1 度しか知らせません(リポジトリごとのメッセージの指紋を `state.json` に保存)。内容が変わると再通知します。

- **メール**: `open-easy-web` と同じ環境変数 `OPEN_EASYWEB_SMTP_HOST/PORT/USERNAME/PASSWORD/FROM`。宛先は `notify.email_to`。
- **LINE**: LINE Notify は 2025-03-31 に終了したため、**LINE Messaging API の push**(チャネルアクセストークン + 自分のユーザー ID)を使います。トークンとユーザー ID は txt ファイルのパスで渡し、値は表示・記録しません。

メッセージはそのまま Claude Code に貼れる形です(対象フォルダ・更新の一覧・手順・「`git pull` しない」「秘密を出さない」の注意つき)。

## 使い方

```bash
cp config.example.toml config.toml        # root・通知先を編集(git 管理外)
cargo build --release
target/release/version-control --dry-run  # 走査して画面データを書き、通知は送らない(内容を表示)
target/release/version-control            # 走査 → 画面データ更新 → 新しい問題だけ通知
target/release/version-control --test-notify   # メール/LINE の疎通試験
target/release/version-control --demo     # 公開デモ用のサンプルデータ(site/demo/)を生成
```

画面は `site/`(`index.html` + `status.json`)に出力されます。**非公開リポジトリ名(`private`)は画面データから除外**されます。crates.io は 1 秒に 1 回までの規約に合わせて待つため、初回の全走査は数分かかります(結果は `registry_cache_hours` の間キャッシュ)。

## 対処法の提示と自動対応(`--fix`)

未対応の脆弱性(RustSec)には、状態表の各行に **具体的な対処法** を添える(`→ 対処: …`)。
* 修正版がある → 「`Cargo.toml` の crate を X 以上にして `cargo update -p crate` → ビルドとテスト」。
* 修正版がない → 登録済みの緩和策(`[[advisory.mitigations]]`。既定は `RUSTSEC-2023-0071` の `rsa` → `aon-co-jp/rsa-rs`)の手順。登録が無ければ「利用箇所と影響を確認、使わないなら外す、代替crateを検討」と正直に書く。
* 緩和策で **差し替え済み**のものは、消さずに `mitigated`(対策済み)として別枠で見せる(経路は誰にも振らない)。注意書き「rsa-rs は実験的・第三者の暗号監査なし」も併記する。

`--fix` は上記を実際に直す。**既定は計画の表示だけ**。
```bash
version-control --dry-run --no-fetch --fix                     # 計画だけ
version-control --fix --apply [--only <repo>] [--push]         # 実行(下の条件つき)
```
* 実行は `config.toml` の `[fix] enabled = true` の機械だけ(**VPS は false のまま**。重いビルドをしない)。`--push` は `[fix] allow_push = true` も要る。
* 作業は GitHub の `origin` を **新規 clone した別フォルダ**(`~/.vc-fix`)で行い、手元の作業ツリーには触れない。
* 流れ: clone → 修正(緩和策の `[patch]` 追加 / `cargo update --precise`) → 対象が registry 由来で残っていないか確認 → `cargo test --no-fail-fast` → 小さな別コミット。**テストが全て通ったときだけ push**。
* 固定(`.deps/…` や `deps.lock`)の写しは、そのリポジトリでは直せない。依存元を直してから `scripts/update-deps.sh <名前>` で固定を更新する、と計画に出す。
* パッチ前から失敗するテスト(環境依存)がある場合は push されない。事前に比較してから手動で。

重い処理: 巡回の検索待ちは並列化済み(aruaru-search への開始間隔は従来どおり 800ms)。ビルドを伴う `--fix --apply` は手元(WSL 等)で。コンパイルや git の待ちは GPU(open-cuda / open-directx)では短縮できないので使っていない。

## 運用

VPS では `easy-web.tokyo/version-control` として静的配信し、systemd タイマーで 1 日数回実行します。手順は [`PORTING.md`](PORTING.md)。

## 確認状況

- メール通知は実働(VPS のタイマー実行で送信、2026-10-28)。**LINE push は未設定**(トークン・ユーザー ID を置いて `--test-notify`)。
- `aruaru-llm` などの稼働判定は「応答するか」だけで、実際の保守能力は見ていません。

## お引越し

別のアカウント・PC・VPS への移し方と**再開用メッセージ**は [`PORTING.md`](PORTING.md)。必要なもの(`config.toml`・`env`・LINE の 2 ファイル)は git 管理外で、値はチャットやコミットに出さない。

---

[運用例と更新履歴](README.md)

## VPS・GitHub間のコミット同期

`version-control` は同期前にブランチ、ahead/behind、追跡済み・未追跡の作業ツリー状態を診断します。`scripts/sync-clones.sh` は既定で読み取り専用です。`--apply` を指定すると、cleanでbehindのみのクローンをfast-forwardし、cleanでaheadのみのクローンにあるコミット済み変更だけを設定済みupstreamブランチへ通常pushします。未コミット・未追跡ファイル、分岐、detached HEAD、fetch/push失敗は `MANUAL` として記録し、保持します。自動stage・自動commitは行いません。GitHub Actionsの定期実行も同じ方針で動きます。`scripts/test-sync-clones.sh` は一時bareリポジトリで双方向同期と危険状態を検証します。
