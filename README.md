> Latest translations / 翻訳の最新版: [0-LATEST-TRANSLATIONS.md](0-LATEST-TRANSLATIONS.md)

# version-control

[日本語版](README.japan.md)

## 2026-12-20　依存更新の自動化

保守ツール本体の `serde_json` の下限を `1.0.157` に変更し、RustSec の 2026-0649、0650、0659 に対応しました。毎日 GitHub Actions で `Cargo.lock` を確認します。自動反映は同じ 1.0 系で版とチェックサムだけが変わり、ビルド・テスト・再照合に成功した場合に限ります。ほかの差分や履歴の競合は手動確認に回します。

GitHub の **Actions → Verify serde_json patches → Run workflow** からも実行できます。main での手動実行は条件を満たせば push します。

0.2.0 では同じロックファイル・依存・導入版の単純な下限勧告をまとめ、最も高い修正版を選びます。警告の詳細は `status.json` に残します。緊急通知はクローンの遅れの件数だけが変わっても再送しません。新しい勧告は再通知します。

`cargo test --locked` で検証できます。自動修正は毎回新しい作業コピーを使い、複数版が混在する場合は手動確認に回します。

## 2026-12-20 · Dependency maintenance

The maintenance tool now requires `serde_json` `1.0.157` or later for RustSec 2026-0649, 0650 and 0659. A daily GitHub Actions check inspects `Cargo.lock`. Only a newer 1.0 patch that changes the version and checksum alone may be published after a successful build, tests and independent lock reconstruction. Other changes and conflicting history require review.

Use **Actions → Verify serde_json patches → Run workflow** to run the same check. Manual runs on main can push qualifying updates.

Version 0.2.0 combines simple lower bounds for the same lock, crate and installed version and selects the highest required fix. Full findings remain in `status.json`. Changes to clone lag alone do not repeat an urgent notification. New advisories trigger a new notification.

Run `cargo test --locked`. Each repair uses a fresh work copy. Multiple locked versions require review.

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

## English

Watches every `aon-co-jp` repository for outdated libraries and stale clones. What the automatic maintainers (`open-cuda`, `aruaru-llm`, `open-cpu`, `open-directx`) cannot cover is turned into a **paste-ready message for Claude Code** and sent by **e-mail and LINE** (Messaging API push; LINE Notify ended 2025-03-31).

- Live: https://easy-web.tokyo/version-control/ — Demo (sample data): https://easy-web.tokyo/version-control/demo/
- Checks `Cargo.toml` (crates.io), `package.json` (npm), `composer.json` (packagist) and whether each clone is behind/diverged from origin.
- Range requirements (`^1.2`, `1.2`) only count a new major (0.x: a new minor) as a gap; `~` also counts minors, `=` everything.
- Majors, stale/diverged clones and unreadable manifests always go to Claude; minor/patch gaps of `~`/`=` pins go to the maintainers while at least one answers its `health_url`, otherwise to Claude.
- It never rewrites dependencies and never runs `git pull`; an unchanged problem is announced only once. Private repository names are left out of the dashboard data.
- E-mail works (sent by the VPS timer, 2026-10-28). **LINE is not set up yet** (place the token and user id, then `--test-notify`).

### Migration
How to move it to another account / PC / VPS and the **resume message** are in [`PORTING.md`](PORTING.md). What you need (`config.toml`, `env`, the two LINE files) is git-ignored; never put the values in chat or commits.

## API 方針: REST 全廃・gRPC / Connect へ (2026-11-04)

### 日本語
- **REST は全廃する。新しい API は REST で作らない。** ブラウザや `curl` から呼ぶ API は **Connect の単純呼び出し**(`POST /<パッケージ>.<Service>/<Method>`、`content-type: application/json`、本文は JSON)、サービス間は **gRPC / gRPC-web**(RPoem の管理API `open_runo.admin.v1.Admin` と同じ流儀)。ストリーミングは、必要になってから。
- **既存の REST は、触るときに順に移す。** 移したら旧 REST の経路は消す。移行が終わるまで残るが、**新規には追加しない**。
- **JSON は RJSON に統一**する(読み込みは `from_str_secure` / `parse_secure` でサイズ・深さ・重複キーの上限つき、書き出しは `rjson::fast`)。ブラウザの WASM に `prost` は入れない(サイズが増えるため)。
- **例外(自分たちの API ではなく、相手の規格が決めているもの)**: ACME、OAuth/OIDC のコールバック、第三者(GitHub など)からの Webhook、ヘルスチェック、静的ファイル配信、OTLP など。これらは規格どおりの HTTP を受ける。
- 参考実装: `RPoem`(`open_runo.admin.v1.Admin`)、`open-easy-web`(`server/src/connect.rs`、`proto/open_easy_web/admin/v1/admin.proto`)。
- ※ このリポジトリのコードが既に方針どおりかどうかは、各リポジトリの現状による。この節は方針の記録であり、コードの変更を意味しない。

### English
- **REST is being abolished. New APIs are not built as REST.** APIs called from browsers or `curl` use **Connect unary calls** (`POST /<package>.<Service>/<Method>`, `content-type: application/json`, JSON body); service-to-service calls use **gRPC / gRPC-web** (the same style as RPoem's admin API `open_runo.admin.v1.Admin`). Streaming only when it is actually needed.
- **Existing REST endpoints are migrated one by one, when they are touched.** The old REST route is removed once migrated. Until migration is finished they remain, but **no new ones are added**.
- **JSON is unified on RJSON**: reading with `from_str_secure` / `parse_secure` (size, depth and duplicate-key limits), writing with `rjson::fast`. `prost` is not put into browser WASM (it would grow the binary).
- **Exceptions (shapes dictated by someone else's standard, not our own API)**: ACME, OAuth/OIDC callbacks, webhooks from third parties (e.g. GitHub), health checks, static file serving, OTLP, and so on. These accept plain HTTP as the standard requires.
- Reference implementations: `RPoem` (`open_runo.admin.v1.Admin`) and `open-easy-web` (`server/src/connect.rs`, `proto/open_easy_web/admin/v1/admin.proto`).
- Note: whether the code in a given repository already follows this policy depends on that repository. This section records the policy; it does not mean the code has been changed.

### Deutsch (KI-Übersetzung, redaktionell überarbeitet; noch nicht von Muttersprachlern geprüft)
- **REST wird vollständig abgeschafft; neue APIs entstehen nicht mehr als REST.** APIs, die aus dem Browser oder per `curl` aufgerufen werden, verwenden **unäre Connect-Aufrufe** (`POST /<Paket>.<Service>/<Methode>`, `content-type: application/json`, JSON-Body). Zwischen Diensten kommen **gRPC bzw. gRPC-web** zum Einsatz, im selben Stil wie die Admin-API von RPoem (`open_runo.admin.v1.Admin`). Streaming wird erst ergänzt, wenn es tatsächlich gebraucht wird.
- **Bestehende REST-Endpunkte werden schrittweise umgestellt, und zwar immer dann, wenn man ohnehin an ihnen arbeitet.** Sobald ein Endpunkt umgestellt ist, wird die alte REST-Route entfernt. Bis zum Abschluss der Migration bleiben die übrigen bestehen, es werden aber **keine neuen mehr hinzugefügt**.
- **JSON wird einheitlich über RJSON verarbeitet**: Gelesen wird mit `from_str_secure` bzw. `parse_secure` (mit Obergrenzen für Größe, Verschachtelungstiefe und doppelte Schlüssel), geschrieben mit `rjson::fast`. `prost` wird nicht in das Browser-WASM aufgenommen, da es die Datei vergrößern würde.
- **Ausnahmen (Schnittstellen, deren Form ein fremder Standard vorgibt und die nicht zu unserer eigenen API gehören)**: ACME, OAuth/OIDC-Callbacks, Webhooks von Drittanbietern (z. B. GitHub), Health-Checks, die Auslieferung statischer Dateien, OTLP und Ähnliches. Diese nehmen, wie vom jeweiligen Standard verlangt, gewöhnliches HTTP entgegen.
- Referenzimplementierungen: `RPoem` (`open_runo.admin.v1.Admin`) und `open-easy-web` (`server/src/connect.rs`, `proto/open_easy_web/admin/v1/admin.proto`).
- Hinweis: Ob der Code eines einzelnen Repositorys diese Richtlinie bereits erfüllt, hängt vom jeweiligen Repository ab. Dieser Abschnitt dokumentiert lediglich die Richtlinie; er besagt nicht, dass der Code schon angepasst wurde.

### Русский (перевод выполнен с помощью ИИ и отредактирован; носителями языка пока не проверен)
- **От REST мы полностью отказываемся; новые API больше не создаются в стиле REST.** API, к которым обращаются из браузера или через `curl`, используют **унарные вызовы Connect** (`POST /<пакет>.<Service>/<Method>`, `content-type: application/json`, тело запроса — JSON). Для взаимодействия между сервисами применяются **gRPC и gRPC-web** — в том же стиле, что и административный API RPoem (`open_runo.admin.v1.Admin`). Потоковая передача данных добавляется лишь тогда, когда в ней действительно возникает необходимость.
- **Существующие REST-эндпоинты переводятся поэтапно — по мере того, как с ними приходится работать.** После перевода старый REST-маршрут удаляется. Пока миграция не завершена, оставшиеся эндпоинты сохраняются, но **новые не добавляются**.
- **Работа с JSON унифицирована на основе RJSON**: чтение — через `from_str_secure` или `parse_secure` (с ограничениями на размер, глубину вложенности и повторяющиеся ключи), запись — через `rjson::fast`. `prost` в браузерный WASM не включается, поскольку это увеличило бы размер файла.
- **Исключения (интерфейсы, форму которых определяет чужой стандарт, а не наш собственный API)**: ACME, обратные вызовы OAuth/OIDC, вебхуки сторонних сервисов (например, GitHub), проверки работоспособности, раздача статических файлов, OTLP и тому подобное. Такие интерфейсы принимают обычный HTTP, как того требует соответствующий стандарт.
- Эталонные реализации: `RPoem` (`open_runo.admin.v1.Admin`) и `open-easy-web` (`server/src/connect.rs`, `proto/open_easy_web/admin/v1/admin.proto`).
- Примечание: соответствует ли код конкретного репозитория этой политике, зависит от самого репозитория. Данный раздел лишь фиксирует политику и не означает, что код уже изменён.

## API 方針の補足: 用語の整理と使い分け (2026-11-04)

### 日本語
**1つに統一するものではなく、別の層の話です。** 「REST の代わり」になるのは Connect・gRPC・GraphQL だけで、WASM は画面を作る技術です。

| 用語 | 何か | REST の代わりか |
|---|---|---|
| REST | URL と HTTP メソッドで操作を表す API の作り方 | 全廃する側 |
| **Connect** | `POST /サービス名/メソッド名` に JSON を送る形式。`curl` でもブラウザの `fetch` でも呼べる | はい(**採用**) |
| **gRPC** | 同じ「サービス/メソッド」の考え方を、バイナリ(protobuf)と HTTP/2 で行う形式。速く、ストリーミングも得意 | はい(**サービス同士に採用**) |
| gRPC-web | gRPC のブラウザ向けの変形版 | はい(必要なら) |
| GraphQL | 欲しい項目を問い合わせる形式 | 一部だけ(**問い合わせ(読み取り)専用**) |
| WASM | Rust をブラウザの中で動かす仕組み | いいえ(画面を作る技術) |

- **ブラウザの画面や `curl` から呼ぶ API は Connect**(POST、JSON を RJSON で読み書き)。ブラウザの WASM は素の gRPC を話せず、Connect なら `fetch` のままで、`prost` を足さずに済む(画面のサイズも増えない)。
- **サービス同士の通信(サーバー間、重い処理、ストリーミング)は gRPC。** 多くは Connect で足りるので、ストリーミングが必要になった所だけ gRPC に上げる。
- **GraphQL は、まとめて問い合わせたいときの読み取り専用。** 書き込み(操作)には使わない。
- **WASM は画面を作る技術として、そのまま使う。** 画面から呼ぶ API が Connect になっただけ。
- 外部の規格が形を決めるもの(ACME、OAuth のコールバック、第三者の Webhook、ヘルスチェック、静的ファイル、OTLP)は、規格どおりの HTTP のまま。
- **迷ったら Connect。**

### English
**These are not alternatives to unify; they sit at different layers.** Only Connect, gRPC and GraphQL can replace REST; WASM is a way to build the UI.

| Term | What it is | Replaces REST? |
|---|---|---|
| REST | API style that expresses operations through URLs and HTTP methods | The thing being abolished |
| **Connect** | `POST /Service/Method` with a JSON body; callable from `curl` and from a browser `fetch` | Yes (**adopted**) |
| **gRPC** | The same service/method idea over binary (protobuf) and HTTP/2; fast, good at streaming | Yes (**for service-to-service**) |
| gRPC-web | A browser-friendly variant of gRPC | Yes (if needed) |
| GraphQL | A query language: ask for exactly the fields you want | Partly (**read-only queries**) |
| WASM | Runs Rust inside the browser | No (a UI technology) |

- **APIs called from browser screens or `curl` use Connect** (POST, JSON read and written with RJSON). Browser WASM cannot speak plain gRPC; with Connect it stays a `fetch`, and `prost` is not needed (the binary does not grow).
- **Service-to-service calls (server to server, heavy work, streaming) use gRPC.** Connect is enough in most places; move a call to gRPC only where streaming is actually needed.
- **GraphQL is read-only**, for queries that gather several pieces of data. It is not used for writes (operations).
- **WASM stays as the way to build the UI.** The API it calls simply became Connect.
- Interfaces whose shape an outside standard dictates (ACME, OAuth callbacks, third-party webhooks, health checks, static files, OTLP) stay plain HTTP.
- **When in doubt, use Connect.**

### Deutsch (KI-Übersetzung, sprachlich überarbeitet; noch nicht von Muttersprachlern geprüft)
**Es geht nicht darum, eine einzige Technik auszuwählen – die Begriffe liegen auf unterschiedlichen Ebenen.** Als Ersatz für REST kommen nur Connect, gRPC und GraphQL in Frage; WASM dagegen ist eine Technik, mit der die Benutzeroberfläche gebaut wird.

| Begriff | Was ist das? | Ersatz für REST? |
|---|---|---|
| REST | Ein API-Stil, bei dem Operationen über URLs und HTTP-Methoden ausgedrückt werden | wird abgeschafft |
| **Connect** | `POST /Dienst/Methode` mit JSON im Body; aufrufbar mit `curl` ebenso wie mit `fetch` im Browser | ja (**gewählt**) |
| **gRPC** | Dasselbe Prinzip aus Dienst und Methode, aber über binäres protobuf und HTTP/2; schnell und gut für Streaming geeignet | ja (**zwischen Diensten**) |
| gRPC-web | Eine für den Browser angepasste Variante von gRPC | ja (bei Bedarf) |
| GraphQL | Abfragesprache, mit der man genau die benötigten Felder anfordert | teilweise (**nur für lesende Abfragen**) |
| WASM | Führt Rust-Code direkt im Browser aus | nein (Technik für die Oberfläche) |

- **APIs, die von Browseroberflächen oder per `curl` aufgerufen werden, verwenden Connect** (POST; JSON wird mit RJSON gelesen und geschrieben). WASM im Browser kann kein reines gRPC sprechen. Mit Connect bleibt es bei einem gewöhnlichen `fetch`, und `prost` ist nicht nötig – die WASM-Datei wird dadurch nicht größer.
- **Für die Kommunikation zwischen Diensten (Server zu Server, rechenintensive Aufgaben, Streaming) wird gRPC eingesetzt.** In den meisten Fällen reicht Connect aus; auf gRPC wird nur dort umgestellt, wo Streaming tatsächlich gebraucht wird.
- **GraphQL dient ausschließlich lesenden Abfragen**, wenn mehrere Informationen gebündelt abgefragt werden sollen. Für Schreibzugriffe (Operationen) wird es nicht verwendet.
- **WASM bleibt die Technik für die Oberfläche.** Geändert hat sich lediglich, dass die aufgerufene API nun auf Connect beruht.
- Schnittstellen, deren Form durch einen externen Standard festgelegt ist (ACME, OAuth-Callbacks, Webhooks von Drittanbietern, Health-Checks, statische Dateien, OTLP), bleiben gewöhnliches HTTP.
- **Im Zweifel: Connect.**

### Русский (перевод выполнен с помощью ИИ и литературно отредактирован; носителями языка пока не проверен)
**Это не варианты, из которых нужно выбрать один, а технологии разных уровней.** Заменить REST могут только Connect, gRPC и GraphQL; WASM же — это способ создания пользовательского интерфейса.

| Термин | Что это | Заменяет REST? |
|---|---|---|
| REST | Стиль построения API, при котором операции выражаются через URL и HTTP-методы | отменяется |
| **Connect** | `POST /Сервис/Метод` с телом в формате JSON; вызывается как из `curl`, так и из браузерного `fetch` | да (**выбран**) |
| **gRPC** | Тот же принцип «сервис — метод», но поверх двоичного формата protobuf и HTTP/2; работает быстро и хорошо подходит для потоковой передачи | да (**для связи между сервисами**) |
| gRPC-web | Адаптированный для браузера вариант gRPC | да (при необходимости) |
| GraphQL | Язык запросов: клиент запрашивает ровно те поля, которые ему нужны | частично (**только запросы на чтение**) |
| WASM | Позволяет выполнять код на Rust прямо в браузере | нет (технология для интерфейса) |

- **API, которые вызываются из браузерных интерфейсов или через `curl`, строятся на Connect** (POST; JSON читается и записывается через RJSON). Браузерный WASM не умеет работать с «чистым» gRPC. С Connect достаточно обычного `fetch`, а `prost` не требуется — размер WASM-файла не увеличивается.
- **Для обмена между сервисами (сервер — сервер, ресурсоёмкие задачи, потоковая передача) применяется gRPC.** В большинстве случаев достаточно Connect; на gRPC переходят только там, где потоковая передача действительно необходима.
- **GraphQL используется только для чтения**, когда нужно получить сразу несколько связанных данных. Для записи (операций) он не применяется.
- **WASM по-прежнему остаётся технологией для интерфейса.** Изменилось лишь то, что вызываемый им API теперь построен на Connect.
- Интерфейсы, форма которых задана внешним стандартом (ACME, обратные вызовы OAuth, вебхуки сторонних сервисов, проверки работоспособности, статические файлы, OTLP), остаются обычным HTTP.
- **Если есть сомнения — выбирайте Connect.**

## ハードウェアに応じた自動保守の拡張(2026-11-06)

### 拡張前後の範囲

| 項目 | 拡張前 | 拡張後 |
|---|---|---|
| 勧告(RustSec)の修正版あり | `--fix --apply`: 一時clone→`cargo update --precise`→テスト→(任意で)main へ push | 同じ。加えて `--pr` で新ブランチ+PR(強制pushなし) |
| 修正版なし | 登録済み緩和策(rsa→rsa-rs)のみ | 同じ |
| マイナー/パッチの互換更新 | 何もしない(通知もしない) | `[fix] lock_refresh` に挙げたリポジトリの `Cargo.lock` を `cargo update`(要件の範囲内)→テスト→コミット/PR |
| 実行資源 | 逐次・1件ずつ | `hw` が コア数・空きメモリ・GPU・aruaru-llm を検出し、リポジトリを並列(コア2つ/メモリ3GiBにつき1)で検証 |
| 失敗時 | 結果を表示のみ | **Claude 宛の通知に回す**(既存の通知と同じメール/LINE)。更新前から失敗か、更新が原因かも判定 |
| 変更の要約 | なし | aruaru-llm が答えれば1文の**参考**要約(判定には使わない) |
| メジャー更新 | Claude 宛通知 | 変更なし(自動では上げない) |

### 資源の使い分け(正直な範囲)
* ビルド・テストは CPU/ディスク/メモリが律速。**GPU(open-cuda / open-directx)では速くならないので使わない**(`--hw` で検出内容は表示)。並列数だけを `hw::workers` が決める。
* aruaru-llm: `Runtime`/`Accelerators`(`POST /aruaru_llm.v1.Llm/...`)で稼働と能力を確認し、答えれば変更の要約(`Generate`)を添える。最終判定は常にテスト結果。
* open-cpu / open-cuda / open-directx は、`[[maintainers]]` の `health_url` が答えれば「稼働」と表示するだけ(それらに処理を委ねる口は、各ツールがAPIを公開してから)。

### 使い方
```bash
version-control --hw                                   # 検出結果と割り振りを表示(走査なし)
version-control --dry-run --no-fetch --fix             # 計画のみ(書き込みなし)
version-control --fix --apply [--only repo] [--pr|--push]
```
安全策: 既定は計画のみ / `[fix] enabled=true` の機械だけ / `--push`・`--pr` は `allow_push`・`allow_pr` が無ければ無視されローカルコミットまで / 強制push禁止 / テスト不合格は push しない / 作業は新規cloneで、手元(VPSを含む)の作業ツリーは**触らない**(未コミット変更があっても影響なし) / 秘密は出さない(`gh` は自身の認証を使う)。

### 確認済み・未確認
* WSL(32コア・GT 730)で `--hw`・計画・`--apply`(RJSON の lock 更新→テスト)まで実機確認。RJSON は更新前から examples のビルドが通らず(`fast` 機能なし)、これを「更新は無関係の失敗」として Claude 宛に回すことを確認。
* **未確認**: 実際の `--pr`(gh での PR 作成)と `--push` の実往復、aruaru-llm が起動している状態での要約(WSLでは未起動)。

## 自動反復開発 `--loop`(Claude Code Desktop 風)/ Automatic repeat development (2026-11-07)

### 日本語
自動保守で足りないものを、メッセージに貼るだけでなく**無人で数回まわして、ある程度の完成度まで進める**機能。
`version-control --loop --only <リポジトリ> [--goal "目的"] [--push]`(目的の既定はそのリポジトリ向けの Claude 用メッセージ)。
- 1周 = 調査 → 確認 → 試作・開発 → 改善 → テスト → デバッグ。担当は `claude -p`(設定 `agent_command`、プロンプトは標準入力)。
- **テストは本ツール自身が実行**(`Cargo.toml`→`cargo test`、`package.json`→`npm test`、pytest。`test_command` で上書き)。失敗の末尾を次の周へ渡す。
- 終了は「テスト成功 かつ 担当の最終行が `LOOP_DONE`」、または `max_cycles`(既定4)。未完了なら**コミットせず**作業フォルダ(`work_dir`)に残す。
- 作業は origin の**新規 clone** だけで行い、手元の作業ツリーは触らない。成功時のみローカルコミット。push は `--push` かつ `[autoloop] allow_push = true` のときだけ。
- 既定は**無効**(`[autoloop] enabled = false`)。本番 VPS では動かさない(ビルドする機械でだけ)。
- 正直な注意: 担当の判断はモデル任せで、完成度の保証ではない。`LOOP_DONE` とテスト成功は必要条件にすぎず、結果は人が見る。単体テストはループ制御(`src/autoloop.rs`)のみで、実際の `claude` 呼び出しの通し実行は未検証。

### English
Beyond pasting a message, this runs **unattended repeat cycles until the work reaches a reasonable level of completion**.
`version-control --loop --only <repo> [--goal "..."] [--push]` (the default goal is the repository's Claude message).
- One cycle = investigate → confirm → prototype/develop → improve → test → debug, performed by `claude -p` (`agent_command`, prompt on stdin).
- **The tool runs the tests itself** (`cargo test` / `npm test` / pytest, override with `test_command`) and feeds the failure tail into the next cycle.
- It stops when tests pass AND the agent's last line is `LOOP_DONE`, or after `max_cycles` (default 4). An unfinished run is **not committed** and stays in `work_dir`.
- Work happens only in a fresh clone of origin; the working tree is untouched. Local commit on success only; push needs `--push` and `[autoloop] allow_push = true`.
- **Off by default** (`[autoloop] enabled = false`); never run it on the production VPS.
- Honest caveat: the agent's judgement is the model's; `LOOP_DONE` plus green tests is necessary, not sufficient — review the result. Only the loop control (`src/autoloop.rs`) is unit-tested; an end-to-end run with the real `claude` has not been verified.


## 無人の自動メンテナンス `--auto` と自己更新 `--self-update` / Unattended maintenance and self-update (2026-11-13)

### 日本語
通知メールに来ていた「依存が古い・脆弱・クローンが遅れている」を、**人が貼り付けなくても直す**ための機能です。**ビルドする機械でだけ**動かし、本番 VPS は従来どおり走査と通知だけです。

`version-control --auto`(= `--fix --apply --pr --sync`)の流れ:

| 対象 | 自動の中身 | 条件 |
| --- | --- | --- |
| クローンが origin より遅れているだけ | 作業ツリーが綺麗なら `git merge --ff-only`(合流・上書きはしない) | `[fix] sync_clones = true`(ビルド不要なので VPS でも可) |
| 脆弱性(RustSec)で修正版あり | `cargo update --precise`。**Cargo.toml の要求が修正版を許さない場合は要求も書き換え**(例: quick-xml 0.38→0.41、time 0.3.41→0.3.47) | `[fix] enabled` |
| 古い要求(crates.io / npm のメジャー・マイナー・パッチ) | 作業コピーで要求を最新に書き換え(演算子と桁は保つ。`0.60`→`0.61`、`^1`→`^3`)→ lock 更新 → **1つずつビルド確認**(`cargo check --all-targets` / `npm run build`)→ 通ったものだけ別コミット → まとめてテスト → ブランチ `vc/upgrade-日付` + PR | `[fix] upgrade = true` と `allow_pr = true` |
| ビルドが通らない更新(破壊的変更) | その依存だけ取り消し、理由つきで報告。`[autoloop] enabled = true` ならエージェント(`claude -p`)が `vc/loop-*` ブランチ + PR で続きを試みる | 任意 |
| 自分自身(version-control) | `--self-update`: 綺麗で遅れているだけなら fast-forward → ビルド → `--version` で起動確認 → 成功したら新しい build で同じ引数を再実行。**失敗したら元のコミットに戻す** | `[selfupdate] enabled = true` |

- **重複させない**: すでに `vc/upgrade-*` の PR が開いていれば新しく作らず「PR待ち」と扱う。PR 済みの依存は「Claude に頼む」メッセージから外れる(通知は「自動対応の結果」と、自動で直せなかったものだけ)。
- **安全策**: 作業は新規 clone のみ(手元の作業ツリーは触らない)/ 強制 push なし / 既定ブランチへは直接 push しない(`--push` 指定と `allow_push` がある場合のみ)/ テスト不合格は push しない(更新前から失敗するテストは「更新は無関係」と明記)/ composer は未対応(報告のみ)/ `upgrade_skip` に書いた依存は触らない / 秘密は表示しない。
- **使い方**: ビルドする機械(手元 PC)の `config.toml` に `[fix] enabled = true / allow_pr = true / upgrade = true / sync_clones = true`、必要なら `[selfupdate] enabled = true` を書き、タスクスケジューラ等で `version-control --auto` を 1日数回。まず `--dry-run --no-fetch --fix` で計画だけ確認できる。部品: `src/bump.rs`(Cargo.toml は `toml_edit` で書式・コメントを保つ、package.json は文字列置換。`version-control --edit-dep FILE NAME LATEST`)、`scripts/upgrade.sh`、`src/selfupdate.rs`。
- **確認済み(2026-11-13)**: 単体試験(要求の書き換え・自己更新の判定と巻き戻し・出力の解釈。Windows でも全39件通る)/ 実 git・実 cargo・実 npm での通し(`itoa 0.4`→`1`、`is-odd ^2`→`^3`: 別コミット+テスト合格、コンパイルが通らない更新は取り消して `ITEM … fail`、脆弱性修正で要求を書き換えて lock が修正版以上に)/ **実 GitHub で PR 作成**(`aon-co-jp/open-fudousan` の PR 1: `thiserror 1→2`、`vc/upgrade-日付`、1コミット、テスト合格)と、**開いた PR がある間は新しく作らない**(再実行で `PR待ち`)/ **自己更新の実バイナリ試験**(古い clone を fast-forward → 実ビルド → `--version` → 新しい build で再実行。ビルド失敗時は元のコミットに戻ることも実機で確認)。
- **未確認(正直に)**: エージェント(`claude -p`)による続行の通し — 子プロセスの `claude` が「Not logged in」で起動できず、エラーが `RESULT … loop error` として正しく報告されることまでしか確認できていない(手元の端末で `claude` にログイン済みなら動くはずだが未実行)。本番 VPS での自己更新の実行(VPS ではビルドを伴うため有効化していない)。composer は未対応(報告のみ)。

### English
Features that fix, **without anyone pasting messages**, what the notification e-mails reported (outdated dependencies, vulnerabilities, stale clones). Run them **only on a machine that may build**; the production VPS keeps scanning and notifying.

`version-control --auto` (= `--fix --apply --pr --sync`):

| Target | What is automated | Needs |
| --- | --- | --- |
| Clone only behind origin | `git merge --ff-only` when the tree is clean (never a merge or overwrite) | `[fix] sync_clones = true` (no build, so the VPS may do it) |
| Vulnerability with a fixed release | `cargo update --precise`; **when the Cargo.toml requirement does not allow the fix, the requirement is raised too** (e.g. quick-xml 0.38→0.41) | `[fix] enabled` |
| Outdated requirement (crates.io / npm major/minor/patch) | In a work copy raise the requirement (operator and precision kept: `0.60`→`0.61`, `^1`→`^3`) → update the lock → **build-check one by one** (`cargo check --all-targets` / `npm run build`) → one commit per success → test everything → branch `vc/upgrade-DATE` + pull request | `[fix] upgrade = true`, `allow_pr = true` |
| Update that does not build (breaking change) | Only that dependency is dropped and reported with the reason; with `[autoloop] enabled = true` the agent (`claude -p`) continues on a `vc/loop-*` branch + PR | optional |
| This program itself | `--self-update`: fast-forward when clean and only behind → build → smoke test (`--version`) → on success re-run with the same arguments with the new build; **on failure the clone returns to its previous commit** | `[selfupdate] enabled = true` |

- **No duplicates**: an open `vc/upgrade-*` pull request means "waiting"; nothing new is created. Dependencies already in a pull request drop out of the "ask Claude" message (the notice carries "automatic results" and what could not be fixed).
- **Safeguards**: fresh clones only (your working tree is never touched) / no force push / never straight to the default branch unless `--push` and `allow_push` / failing tests are never pushed (a failure that already existed is marked "unrelated") / composer is report-only / `upgrade_skip` names are never touched / secrets are never printed.
- **Usage**: on the build machine put `[fix] enabled = true / allow_pr = true / upgrade = true / sync_clones = true` (and optionally `[selfupdate] enabled = true`) in `config.toml` and run `version-control --auto` a few times a day (Task Scheduler etc.). Preview with `--dry-run --no-fetch --fix`. Parts: `src/bump.rs` (`toml_edit` keeps Cargo.toml layout and comments; package.json by text replacement; `version-control --edit-dep FILE NAME LATEST`), `scripts/upgrade.sh`, `src/selfupdate.rs`.
- **Verified (2026-11-13)**: unit tests (all 39 pass on Windows too); end-to-end with real git/cargo/npm (`itoa 0.4`→`1`, `is-odd ^2`→`^3`: separate commit + passing tests; a non-compiling update is reverted and reported as `ITEM … fail`; a vulnerability fix that needs a raised requirement ends with the lock at or above the fixed version); **a real GitHub pull request** (`aon-co-jp/open-fudousan` PR 1: `thiserror 1→2`, `vc/upgrade-DATE`, one commit, tests passing) and **no second PR while one is open** (a re-run reports `PR待ち`); **self-update with the real binary** (old clone fast-forwarded → real build → `--version` → re-run with the new build; the rollback on a failed build was also seen for real).
- **Not verified (honestly)**: the agent continuation with `claude -p` — the child `claude` process reported "Not logged in", so only the error path (reported as `RESULT … loop error`) was seen; self-update on the production VPS (it builds, so it is not enabled there); composer is report-only.

### 手元PCでの常時運転(2026-11-13登録)/ Always-on setup on the PC
- **日本語**: Windows タスク `version-control-auto`(毎日 12:40、逃した場合は起動後すぐ、1回最大6時間、同時起動なし)が `scriptsun-auto.cmd` を実行し、`version-control --auto --dry-run --no-api` を回す(`--dry-run` は**通知メールを送らない**意味で、修正と PR 作成は行う。メールは VPS 側の分だけ)。ログは `run-auto.log`(git 管理外)。手元の `config.toml` の `[fix]` は `enabled = true / allow_pr = true / upgrade = true / upgrade_max = 3 / sync_clones = false / max_workers = 2`(作業中のクローンには触れない・PR だけ・1リポジトリ3依存まで)。**止める**: `Disable-ScheduledTask version-control-auto`(消すなら `Unregister-ScheduledTask`)、または `config.toml` の `[fix] enabled = false`。PR はマージするまで開いたままで、その間は重ねて作らない。
- **English**: The Windows task `version-control-auto` (daily 12:40, catches up after a missed run, 6 h limit, no overlap) runs `scriptsun-auto.cmd` = `version-control --auto --dry-run --no-api` (`--dry-run` here only means **no notification e-mail**; fixes and pull requests still happen; the VPS sends the e-mails). Log: `run-auto.log` (git-ignored). The PC's `config.toml` `[fix]` is `enabled / allow_pr / upgrade / upgrade_max = 3 / sync_clones = false / max_workers = 2` (never touches working clones, pull requests only, 3 dependencies per repository). **Stop**: `Disable-ScheduledTask version-control-auto` (or `Unregister-ScheduledTask`), or set `[fix] enabled = false`. A pull request stays open until merged; no second one is made meanwhile.

### PR の増えすぎ・見落とし対策(`--review`、2026-11-13)/ Keeping the pull requests manageable
- **日本語**: ①1回に新しい PR を作るリポジトリは最大 `[fix] upgrade_max_repos`(既定5)まで、1リポジトリ3依存まで。残りは翌日。②`--review`(`--auto` に含まれる)が、開いている `vc/upgrade-*` PR を毎回点検する。PR 本文には機械可読の `<!-- vc-upgrade: 名前 | 旧要求 | 新版 -->` が入っていて、**全部が宣言した範囲内(メジャーなし。0.x はマイナーも不可)・GitHub がマージ可能・CI の失敗なし・まとめてのテスト合格**のものだけ、`[review] auto_merge = true` のとき squash マージしてブランチを消す。**メジャーは絶対にマージせず**、開いたまま「何を確認するか」(依存名・新旧・リリースノートの場所)を列挙する。一覧のない PR(古い形式)も人の確認に回す。③結果は `auto-report.txt`(git 管理外、`--auto`/`--review` のたびに上書き)に残る。通知メールが出ない手元 PC ではここを見る。④脆弱性データベース(advisory-db)の更新が履歴の書き換えで `pull --ff-only` に失敗し続け、古いデータで走査していた不具合を、fetch + reset に直した。
- **English**: (1) At most `[fix] upgrade_max_repos` repositories (default 5) get a new pull request per run, 3 dependencies each; the rest wait for tomorrow. (2) `--review` (part of `--auto`) triages the open `vc/upgrade-*` pull requests every run. Each body carries machine-readable `<!-- vc-upgrade: name | old requirement | new version -->` lines; **only** a pull request whose changes all stay inside the declared range (no major; for 0.x no minor either), that GitHub reports mergeable, with no failed check and our own full test run passed is squash-merged (branch deleted) when `[review] auto_merge = true`. **Majors are never merged**: the pull request stays open and the report lists what to check (dependency, old and new version, where the release notes are). Pull requests without the list (old format) go to a person. (3) The outcome is kept in `auto-report.txt` (git-ignored, overwritten on every `--auto`/`--review`); read it on the PC, which sends no e-mail. (4) The advisory-db refresh used `pull --ff-only`, which failed for good after an upstream history rewrite and left the scan on stale advisories; it now fetches and resets.
- **確認済み / Verified**: 判定ロジックの単体試験(マーカー・メジャー判定・マージ条件)、実 GitHub の PR #1 の点検(一覧が無いので開いたまま、マージされない)。**未確認 / Not verified**: 実際の自動マージ(`gh pr merge`)— 互換範囲内の PR がまだ無い。最初の1件が来たときに `auto-report.txt` で確認すること。/ A real automatic merge (`gh pr merge`): no in-range pull request exists yet; check `auto-report.txt` when the first one appears.

## REST 全廃の状況 / REST abolition status (2026-11-24)

**日本語.** version-control 自身は HTTP サーバーを持たず(巡回ツール)、公開する REST はありません。呼び出す側は Connect に揃えました: aruaru-llm は `POST /aruaru_llm.v1.Llm/Generate`、aruaru-search は `POST /aruaru_search.v1.Search/Search`(本文 `{"q","n"}`)。旧 `GET /v1/search` は aruaru-search 側で削除済みだったため、この移行で検索の巡回が再び動く。通知先 `notify_url` は easy-web.tokyo 側の仕様に従う。単体テスト 42 件 pass。実サーバーへの通し確認は未実施(未検証)。

**English.** version-control is a patrol tool and runs no HTTP server, so it exposes no REST API. Its client calls now use Connect: aruaru-llm `POST /aruaru_llm.v1.Llm/Generate`, aruaru-search `POST /aruaru_search.v1.Search/Search` (body `{"q","n"}`). The old `GET /v1/search` had already been removed from aruaru-search, so the search patrol was broken until this change. `notify_url` follows easy-web.tokyo. 42 unit tests pass. A run against live servers has **not** been done (unverified).


## Versionless API の方針 / Versionless API policy (2026-11-25)
**日本語**: このリポジトリのAPIは **Versionless**(URL・パッケージ名に `v1` 等を付けず、互換性を壊さず足すだけで進化させる)。欄は足すだけ・足す欄は省略可能・知らない欄は無視・名前変更は新名を足して旧を非推奨に(期限は既定で6か月以上、使用0を確認してから削除)・enumは未知の値を許容・安全上の緊急修正は例外。既存の `.v1` は呼び出し側を壊さないよう当面残し、版なしの別名を追加して段階的に畳む。詳細・出典は [`runo/API-POLICY.md`](https://github.com/aon-co-jp/runo/blob/main/API-POLICY.md) 末尾。適用はこれから順に行う。
**English**: This repository's APIs are **Versionless**: no `v1` in URLs or package names; evolve by adding only, without breaking compatibility. Only add fields, new fields are optional, ignore unknown fields, rename by adding the new name and deprecating the old (default deadline 6 months or more, remove only after confirming zero use), tolerate unknown enum values, emergency security fixes are the exception. Existing `.v1` names stay for now so callers do not break; a versionless alias is added and `.v1` is retired in stages. Details and sources: the end of [`runo/API-POLICY.md`](https://github.com/aon-co-jp/runo/blob/main/API-POLICY.md). Rollout is step by step.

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

## VPS and GitHub commit synchronization

`version-control` diagnoses branch, ahead/behind and tracked or untracked worktree state before synchronizing clones. `scripts/sync-clones.sh` is read-only by default. With `--apply`, it fast-forwards only clean behind-only clones and normally pushes only already committed, clean ahead-only commits to that clone's configured upstream branch. Dirty or untracked files, diverged history, detached HEADs, and push/fetch failures are reported as `MANUAL` and preserved. The automation never stages or creates commits. Scheduled GitHub Actions runs apply the same policy; `scripts/test-sync-clones.sh` verifies both directions and unsafe states with temporary bare repositories.
