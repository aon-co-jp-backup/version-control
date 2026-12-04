# POLICY

## 自動反復開発の方針 / Auto-loop policy (2026-11-07)

### 日本語
- 既定は無効。有効化は、ビルドしてよい手元の機械の `config.toml` だけ。本番 VPS では有効にしない。
- 作業は origin の新規 clone のみ。手元の作業ツリー・他リポジトリには触れない。
- 完了条件は「テスト成功 かつ `LOOP_DONE`」。満たさない結果はコミットしない。
- push は `--push` と `allow_push = true` の両方が必要。秘密(トークン・鍵)は出力・コミットしない。
- 依存の書き換え(`--fix`)と同様、結果は人が確認する。完成度の保証はしない。

### English
- Disabled by default; enable it only in `config.toml` on a local machine that may build — never on the production VPS.
- Work happens only in a fresh clone of origin; the working tree and other repositories are never touched.
- Completion = green tests AND `LOOP_DONE`; anything less is not committed.
- Pushing needs both `--push` and `allow_push = true`. Secrets (tokens, keys) are never printed or committed.
- As with `--fix`, a human reviews the result; no completeness is guaranteed.

## REST 全廃の状況 / REST abolition status (2026-11-24)

**日本語.** version-control 自身は HTTP サーバーを持たず(巡回ツール)、公開する REST はありません。呼び出す側は Connect に揃えました: aruaru-llm は `POST /aruaru_llm.v1.Llm/Generate`、aruaru-search は `POST /aruaru_search.v1.Search/Search`(本文 `{"q","n"}`)。旧 `GET /v1/search` は aruaru-search 側で削除済みだったため、この移行で検索の巡回が再び動く。通知先 `notify_url` は easy-web.tokyo 側の仕様に従う。単体テスト 42 件 pass。実サーバーへの通し確認は未実施(未検証)。

**English.** version-control is a patrol tool and runs no HTTP server, so it exposes no REST API. Its client calls now use Connect: aruaru-llm `POST /aruaru_llm.v1.Llm/Generate`, aruaru-search `POST /aruaru_search.v1.Search/Search` (body `{"q","n"}`). The old `GET /v1/search` had already been removed from aruaru-search, so the search patrol was broken until this change. `notify_url` follows easy-web.tokyo. 42 unit tests pass. A run against live servers has **not** been done (unverified).


## Versionless API の方針 / Versionless API policy (2026-11-25)
**日本語**: このリポジトリのAPIは **Versionless**(URL・パッケージ名に `v1` 等を付けず、互換性を壊さず足すだけで進化させる)。欄は足すだけ・足す欄は省略可能・知らない欄は無視・名前変更は新名を足して旧を非推奨に(期限は既定で6か月以上、使用0を確認してから削除)・enumは未知の値を許容・安全上の緊急修正は例外。既存の `.v1` は呼び出し側を壊さないよう当面残し、版なしの別名を追加して段階的に畳む。詳細・出典は [`runo/API-POLICY.md`](https://github.com/aon-co-jp/runo/blob/main/API-POLICY.md) 末尾。適用はこれから順に行う。
**English**: This repository's APIs are **Versionless**: no `v1` in URLs or package names; evolve by adding only, without breaking compatibility. Only add fields, new fields are optional, ignore unknown fields, rename by adding the new name and deprecating the old (default deadline 6 months or more, remove only after confirming zero use), tolerate unknown enum values, emergency security fixes are the exception. Existing `.v1` names stay for now so callers do not break; a versionless alias is added and `.v1` is retired in stages. Details and sources: the end of [`runo/API-POLICY.md`](https://github.com/aon-co-jp/runo/blob/main/API-POLICY.md). Rollout is step by step.

## API 方針: REST 全廃・gRPC / Connect へ
**日本語**: このリポジトリでは **REST API を新規に作らない**。ブラウザ・`curl` から呼ぶ API は **Connect の単純呼び出し**(`POST /<パッケージ>.<Service>/<Method>`、`content-type: application/json`)、サービス間は **gRPC / gRPC-web**。GraphQL は読み取り専用。既存の REST は触るときに移し、移したら旧経路は消す。JSON は RS-JSON(`from_str_secure` / `parse_secure`)で読む。例外は相手の規格が形を決めるもの(ACME、OAuth/OIDC のコールバック、第三者の Webhook、ヘルスチェック、静的ファイル、OTLP)のみ。迷ったら Connect。正本は [`runo/API-POLICY.md`](https://github.com/aon-co-jp/runo/blob/main/API-POLICY.md)。
**English**: This repository **does not add new REST APIs**. APIs called from browsers or `curl` use **Connect unary calls** (`POST /<package>.<Service>/<Method>`, `content-type: application/json`); service-to-service calls use **gRPC / gRPC-web**. GraphQL is read-only. Existing REST is migrated when touched and the old route is removed. Read JSON with RS-JSON (`from_str_secure` / `parse_secure`). Exceptions are only shapes dictated by someone else's standard (ACME, OAuth/OIDC callbacks, third-party webhooks, health checks, static files, OTLP). When in doubt, use Connect. Source of truth: the link above.

## 完成まで作り切る方針 / Finish everything policy (2026-11-27)
**日本語**: 全リポジトリで、**未確認は自動で確認し、未実施は実施し、未了は完成させる**(確認を求めず進める)。使用頻度が低いと判断される機能や、**1から作り直す大規模開発になる内容でも、やめずに最後まで開発・TEST・DEBUGする**(別の方式で済ませない、後回しにしない)。進め方: 調査(英語・日本語の検索とGitHub) → 設計 → 実装 → 実機/実データで確認 → 失敗は原因を直して再試験 → README・CLAUDE・PORTING・POLICY を日英で更新 → push。「できた」と書くのは実測した範囲だけ、確認できなかった所は「未確認」と正直に書く。例外(確認を取る): 元に戻せない削除、秘密の公開、所有者の認証・決済・実機操作が要るもの、利用者のシステム設定の変更。
**English**: In every repository, **verify what is unverified, do what is not yet done, and finish what is unfinished** automatically, without asking. Even features that look rarely used, or work that means **a large rewrite from scratch, are developed, tested and debugged to the end** (no substituting another approach, no postponing). Method: research (English and Japanese search plus GitHub) -> design -> implement -> verify on real devices or data -> fix causes and retest on failure -> update README, CLAUDE, PORTING and POLICY in Japanese and English -> push. Write "done" only for what was measured, and say "unverified" honestly for the rest. Exceptions that still need confirmation: irreversible deletions, publishing secrets, anything needing the owner's authentication, payment or real-device actions, and changes to the user's system settings.
- **2026-12-02 クローン無人保守 / Unattended clone sync**: `scripts/sync-clones.sh`(ff-onlyのみ、未コミット・分岐・書き換え済みは `MANUAL` で触らない、既定dry-run)と Actions `vps-sync-clones`(要 `VPS_SSH_KEY`・`VPS_HOST`)。詳細は PORTING.md 末尾。*ff-only sync of clean behind-only clones; dirty/diverged/rewritten are never touched and reported as MANUAL; details at the end of PORTING.md.*

## 2026-12-04 通知を減らす: 保留と週1回のまとめ / Fewer notices: holds and a weekly digest

**日本語**
- **保留**(`holds.toml`): 調べたうえで見送る版上げを、リポジトリ名(`*` 可)・依存名・見直し期限・理由で書くと、期限まで通知も自動更新もしません。期限を過ぎるとまた通知します。脆弱性・分岐・読めないクローンは保留できません。最初の1件は `aruaru-IME` の `windows`(2027-03-01 まで)。
- **まとめ通知**(`[policy] digest_days`、既定 7): 普通の版上げとクローンの遅れは7日に1回まとめて送ります。脆弱性・分岐・エラーはすぐ送ります。`0` で毎回、`--force` で今すぐ。
- 実測: 単体46件成功(2件は対象外)。手元の dry-run(取得なし)で保留の表示を確認。まとめの日数待ちの実運用はまだ観察していません。
- 自動で直す仕組み(`--auto`: 版上げ→ビルドと試験→ブランチと PR)は、ビルドできる機械で `[fix]` を有効にした場合だけ動きます。今回は設定を変えていません。

**English**
- **Holds** (`holds.toml`): list a repository (or `*`), dependency, review date and reason to stop notices and automatic upgrades until that date; afterwards it is announced again. Vulnerabilities, diverged and unreadable clones cannot be held. First entry: `windows` in `aruaru-IME` until 2027-03-01.
- **Digest** (`[policy] digest_days`, default 7): ordinary upgrades and lagging clones are sent together once in seven days; vulnerabilities, divergence and errors are sent at once. `0` sends every run; `--force` sends now.
- Verified: 46 unit tests pass (2 ignored); a local dry run (no fetch) shows the hold. The multi-day digest has not yet been observed in operation.
- Automatic fixing (`--auto`: upgrade, build and test, branch and PR) only runs on a build machine with `[fix]` enabled; no setting was changed.
