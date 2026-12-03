# 10 ビルド・テスト・CI・リリース

## この文書の範囲

開発環境、署名、プロジェクト生成、パッケージテストと UI テストの実行方法、UI テストのシナリオと CI からの除外、アクセシビリティ監査の基準線、CI ワークフロー、`main` の保護と `device-verified`、リリースとタグ、CHANGELOG、OpenSpec の運用、ADR の一覧を定義する。
手順の原本は [CONTRIBUTING](../../CONTRIBUTING.md)、[README](../../README.md)、[Tests/UITests/README.md](../../Tests/UITests/README.md)、[実機確認手順](../device-validation.md) で、ここでは再実装に必要な事実を集約し、原本との差を明記する。
要件は [ui-test-automation](../../openspec/specs/ui-test-automation/spec.md) と [repository-release-workflow](../../openspec/specs/repository-release-workflow/spec.md) にある。

## 1. 開発環境

| 項目 | 値 | 出典 |
|---|---|---|
| 文書上の基準環境 | Xcode 26.3（17C529）、Swift 6.2.4 | [README](../../README.md)「テスト」、[CONTRIBUTING](../../CONTRIBUTING.md)「テストと検証」、[ADR 0002](../decisions/0002-first-implementation.md) |
| CI の環境 | GitHub Actions `macos-26`。`/Applications/Xcode_26*.app` のうち `sort -V` で最新のものを `xcode-select` で選ぶ。なければ `::error::No Xcode 26 is installed on this runner` で失敗 | `.github/workflows/ci.yml`（`verify`、`ui-tests-shard`） |
| 記録にある他の環境 | Xcode 26.6（Swift 6.3.3。`ContentView.swift` の型チェックのタイムアウトを #1 で修正）、管理者の Mac の macOS 27.2.1・Xcode 27.2・Swift 6.4.2 | [CHANGELOG](../../CHANGELOG.md) 0.1.0・0.2.0、[検証記録](../validation.md) |
| 言語モード | Swift 6（`SWIFT_VERSION: '6.0'`、`swift-tools-version: 6.0`） | `project.yml`、`Package.swift` |
| デプロイ対象 | iOS 17.0。パッケージは iOS 17 / macOS 14 | `project.yml`、`Package.swift` |
| プロジェクト生成 | XcodeGen（`brew install xcodegen`）。バージョンの固定はない | `.github/workflows/ci.yml` |
| OpenSpec CLI | `openspec`（`openspec/config.yaml` の schema `spec-driven`）。バージョンは `main` では固定していない（作業時は 2.2.0 を使用） | `openspec/config.yaml` |
| その他 | `jq`（CI の Simulator 選択）、`python3`（`scripts/configure_cloud.py`）、GitHub CLI `gh`（`device-verified` の付与） | `.github/workflows/ci.yml`、[CONTRIBUTING](../../CONTRIBUTING.md) |

## 2. 署名

| ファイル | Git | 内容 |
|---|---|---|
| `Config/Signing.xcconfig` | 管理する | `DEVELOPMENT_TEAM =`（空）と `#include? "Signing.local.xcconfig"`。`project.yml` の `configFiles` で Debug・Release の両方に適用 |
| `Config/Signing.local.xcconfig.example` | 管理する | `DEVELOPMENT_TEAM = YOURTEAMID` の雛形 |
| `Config/Signing.local.xcconfig` | `.gitignore` 済み | 自分の10文字の Team ID |

- Team ID はコミットするファイルに入れない（[ADR 0004](../decisions/0004-team-id-and-published-history.md)、#11）。
- Team ID を書かない場合は署名なしになる。Simulator ビルドと CI はこの状態で、`CODE_SIGNING_ALLOWED=NO` を付けて動く。
- `CODE_SIGNING_ALLOWED=NO` でも UI テストは Simulator で起動・実行できる（[検証記録](../validation.md)「UI テストの CI 実行」）。ただし App Group を使う共有ストアは開けない前提で、該当クラスは CI から除外する（§5.4）。
- 実機・CloudKit には実在の Bundle ID と App Group が必要。`project.yml` の `KAKEIBO_BUNDLE_ID`・`KAKEIBO_APP_GROUP` を変えるか、`scripts/configure_cloud.py` で `project-cloud.yml` を生成する（[02 §7](02-architecture.md)）。
- `.gitignore` は証明書・プロファイル（`*.p12`、`*.cer`、`*.mobileprovision`、`*.provisionprofile`、`AuthKey_*.p8`）、`xcuserdata/`、ビルド生成物、`.rollback/` を除外する。

## 3. プロジェクトの生成

- 設定元は `project.yml`。`xcodegen generate` で `PersonalKakeibo.xcodeproj` を生成する。
- `project.pbxproj` は Git 管理下にある。スキーム `PersonalKakeibo` は `xcodegen generate` で作られるため、`xcodebuild` の前に必ず生成する（CI も毎回生成する）。
- CloudKit 構成は `xcodegen generate --spec project-cloud.yml`。

## 4. パッケージテスト（`swift test`）

### 4.1 実行

```sh
CLANG_MODULE_CACHE_PATH=/tmp/kakeibo-clang-cache \
SWIFTPM_MODULECACHE_OVERRIDE=/tmp/kakeibo-swift-cache \
swift test --scratch-path /tmp/personal-kakeibo-build --disable-sandbox
```

- Mac（macOS 14 以上）で実行する。iOS Simulator は使わない。
- `PersistenceTests` は `path: "."`（リポジトリ全体）を対象に `sources` で絞る。SwiftPM は `.gitignore` と無関係にリポジトリを走査するため、Git 管理外の `.rollback/` に `PrivacyInfo.xcprivacy` があると `multiple resources named 'PrivacyInfo.xcprivacy'` で失敗する。新規クローンで実行するか `.rollback/` を一時的に外へ移す（[README](../../README.md)「テスト」）。

### 4.2 テストターゲットと対象

| ターゲット | 対象コード | 主な観点（クラス名、テスト数） |
|---|---|---|
| `PersonalKakeiboDomainTests` | `PersonalKakeiboDomain` | `DomainTests`（4）、`FinanceRulesTests`（5）、`PlanningTests`（6）、`InstallmentScheduleTests`（9）、`InstallmentRulesTests`（9）、`BonusScheduleTests`（9）、`BonusRulesTests`（7）、`CommitmentOverviewTests`（8）、`ContractFilterTests`（3）、`QuickSubscriptionTests`（6）、`HistoryPaymentsTests`（5）、`RecordLinkTests`（6）、`PaymentRevertTests`（3）、`AssetCostEstimateTests`（6） |
| `PersistenceTests` | Infrastructure 全体、`KakeiboViewModel`・`FinanceViewModel`・`QuickExpenseViewModel`、Application | `PersistenceTests`（11、保存・移行・rollback）、`PlanningPersistenceTests`（12、予算・繰り返し予定・旧 JSON）、`IntegratedFinanceTests`（6）、`InstallmentUseCaseTests`（13）、`InstallmentBackupTests`（4、JSON v5）、`BonusUseCaseTests`（10）、`BonusBackupTests`（4、JSON v6）、`RecordedPaymentTests`（19）、`SavingsTests`（3）、`LegacyRetentionTests`（1）、`FreshStartTests`（3）、`LastContractCategoryTests`（2）、`QuickExpenseTests`（4）、`WidgetEntryTests`（8）、`UITestScenarioTests`（6、シナリオの内容と実行日に依存しないこと） |

テスト数は `func test` の数（2026-12-03 時点の作業ツリー）。SwiftData はテスト用ストア、通知は `ReminderScheduling` の代替を使う（[README](../../README.md)「テスト」）。

## 5. UI テスト（`xcodebuild test`）

### 5.1 実行

スキーム `PersonalKakeibo` の test アクションは `PersonalKakeiboUITests` だけを含む。

```sh
xcodegen generate
xcodebuild test -project PersonalKakeibo.xcodeproj -scheme PersonalKakeibo \
  -destination 'platform=iOS Simulator,name=<Simulator 名>' \
  -skip-testing:PersonalKakeiboUITests/QuickExpenseUITests \
  -skip-testing:PersonalKakeiboUITests/WidgetRegistrationUITests \
  -skip-testing:PersonalKakeiboUITests/InlineWidgetDisabledButtonsUITests \
  -skip-testing:PersonalKakeiboUITests/PersistentLaunchUITests \
  CODE_SIGNING_ALLOWED=NO
```

除外4クラスは実機または署名した Simulator で `-only-testing:` を付けて実行する（[実機確認手順](../device-validation.md)「CI が除外した UI テストの実行」）。

### 5.2 起動引数

| 引数 | 読む場所 | 意味 |
|---|---|---|
| `-uiTestScenario <名前>` | `UITestScenario.requestedName`（UserDefaults キー `uiTestScenario`） | メモリ上のストアと専用の UserDefaults（suite `com.example.PersonalKakeibo.uitest`。起動ごとに `removePersistentDomain` で空にする）で起動する。未知の名前は `UITestScenario.Failure.unknown` →「UIテストのシナリオ「<名前>」は存在しません。使えるのは empty、accountsOnly、withContracts、withRecordedPayments です。」。suite を開けなければ「UIテスト用の設定領域を開けません。」 |
| `-hasCompletedWelcome YES|NO` | `DevicePreferences`（キー `hasCompletedWelcome`） | 初回案内を出すかどうか。シナリオ起動でも、この値だけは専用 UserDefaults へ引き継ぐ（`UITestScenario.isolatedDefaults`） |
| 引数なし（`-hasCompletedWelcome` のみ） | — | 実際の永続ストアと App Group を使う通常起動 |

シナリオのストアは `ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)` と `KakeiboMigrationPlan` で作り、`store.seed()`（初期ジャンル9件）の後に内容を入れる。シナリオ用の UserDefaults では `DevicePreferences.setDefault` が `SharedStore.reloadWidgets()` を呼ばない。

### 5.3 シナリオの内容

`PersonalKakeibo/Infrastructure/UITestScenario.swift`（`UITestScenario`）。日付はすべて起動時の `now` から作る（固定日を使わない）。`today` = `Month.calendar.startOfDay(for: now)`、口座の開始日（`openingDate`）= `now` の2か月前。

| シナリオ | 内容 |
|---|---|
| `empty` | 初期ジャンルだけ |
| `accountsOnly` | 口座「シナリオ銀行」（`bank`、開始残高 300,000）と「シナリオカード」（`creditCard`、0） |
| `withContracts` | 上の2口座＋「シナリオ現金」（`cash`、0）。最初の支出ジャンルで、サブスク「シナリオ配信サービス」（予定額 1,490、開始日・初回支払日 = today）、分割払い「シナリオ分割払い」（購入額 120,000、支払総額 120,000、12回、購入日 = today の1か月前、初回支払日 = today、支払元 = 銀行、未払口座 = カード）。支払予定を today の3か月後まで生成。当月の月間予算 100,000 |
| `withRecordedPayments` | `accountsOnly` の2口座。サブスク（1,490）と分割払い（購入額 120,000、支払総額 121,200、12回）を登録して3か月後まで予定を生成し、サブスクの最初の予定を 1,490 で記録、分割払いの最初の予定を予定額と提案された元本・利息の内訳で記録。支出 3,000（メモ「返金のある支出」）と、その返金 1,000、支出 500（メモ「普通の支出」）。すべて today、口座は銀行 |

### 5.4 UI テストのクラス

| クラス | テスト数 | 起動 | CI |
|---|---|---|---|
| `AccessibilityAuditUITests` | 5 | `withContracts` | shard `audit-and-welcome` |
| `FreshStartNavigationUITests` | 2 | `empty`（`-hasCompletedWelcome` YES / NO） | shard `audit-and-welcome` |
| `RecordedPaymentUITests` | 8 | `withRecordedPayments` | shard `audit-and-welcome` |
| `InstallmentRegistrationUITests` | 8 | `empty` | shard `installment-and-entry` |
| `RegistrationEntryUITests` | 6 | 各シナリオ | shard `installment-and-entry` |
| `SubscriptionQuickUITests` | 6 | 各シナリオ | shard `quick-subscription-and-home` |
| `HomeCommitmentUITests` | 5 | 各シナリオ | shard `quick-subscription-and-home` |
| `HistoryPaymentsUITests` | 5 | 各シナリオ | shard `quick-subscription-and-home` |
| `SubscriptionServiceSelectionUITests` | 5 | `empty` | shard `service-selection` |
| `QuickExpenseUITests` | 1 | 通常起動。ホーム画面（`com.apple.springboard`）の Widget を操作 | **除外** |
| `WidgetRegistrationUITests` | 2 | 同上 | **除外** |
| `InlineWidgetDisabledButtonsUITests` | 1 | 同上 | **除外** |
| `PersistentLaunchUITests` | 2 | 通常起動。再起動をまたいで永続ストアを確認。名前に乱数の接尾辞を付ける | **除外** |

- 除外の理由と一覧は [Tests/UITests/README.md](../../Tests/UITests/README.md) と `ci.yml` のコメントの2か所にあり、同時に更新する。
- ウィジェットの3クラスはホーム画面の言語・配置に依存する。`PersistentLaunchUITests` は永続ストアに名前付きデータを足すため、実データの端末で実行しない（[実機確認手順](../device-validation.md)）。
- Widget のコンパイル条件 `KAKEIBO_INLINE_WIDGET_TESTING` を定義すると、`KakeiboEntryWidget` の枠に Widget 内入力の画面（`systemLarge`）を出す（`PersonalKakeiboWidget/KakeiboEntryWidget.swift`（`KakeiboEntryWidget.body`））。過去の検証で、Widget 追加の自動操作を避けるために使った（[検証記録](../validation.md) 2026-10-27）。`project.yml` には定義がない。

### 5.5 アクセシビリティ監査の基準線

`Tests/UITests/AccessibilityAuditUITests.swift`（`AccessibilityAuditUITests`）。

1. `-hasCompletedWelcome YES -uiTestScenario withContracts` で起動し、タブ（入力・履歴・ホーム・管理・設定）を選び、スクリーンショットを `audit-<タブ>` の名前で結果バンドルに残す（`lifetime = .keepAlways`）。
2. `performAccessibilityAudit` の各指摘を `knownIssues`（基準線）と照合する。照合の鍵はタブ・種類・ラベル。種類は `compactDescription` の接頭辞 `Contrast failed`、`Contrast nearly passed`、`Dynamic Type font sizes are partially unsupported` で決める。ラベルは完全一致、または `isPattern` のとき正規表現（日付など）。
3. `issue.element == nil` の指摘は、同じタブ・同じ種類で、ラベル付きの指摘がまだ使っていない基準線の項目を1件消費する。消費できなければ失敗。
4. 基準線にない指摘・基準線の件数を超える指摘は失敗（ハンドラが `false` を返す）。`continueAfterFailure = true` で全件を出す。
5. すべての指摘を `AUDIT[<タブ>] known|NEW type=… | … | label=… elementType=… frame=…` の形でログに出す。
6. 基準線の各項目は理由を持つ（標準の Section 見出し、バーの裏の要素、無効の「保存」ボタン、副次ラベル、監査の測定と一致しない、Dynamic Type の原因未調査）。追跡先は [#25](https://github.com/GooBitGitKome/personal-kakeibo/issues/25)。指摘を直した・説明できたら項目を消す。

画面の文言やレイアウトを変えると基準線のラベルが変わり、監査が失敗する。その場合は基準線を更新する。

## 6. CI（`.github/workflows/ci.yml`）

### 6.1 起動条件と共通設定

- `pull_request`（全ブランチ）と `main` への `push`。
- `permissions: contents: read`。
- `concurrency: group: ci-${{ github.ref }}`、`cancel-in-progress: true`。

### 6.2 ジョブ

| ジョブ ID | 表示名（必須チェック名） | ランナー | 手順 |
|---|---|---|---|
| `verify` | `Package tests and Simulator build` | `macos-26`、60分 | checkout → Xcode 26 の選択 → `swift test`（§4.1 と同じコマンド）→ `brew install xcodegen` と `xcodegen generate` → `xcodebuild build -project PersonalKakeibo.xcodeproj -scheme PersonalKakeibo -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO` |
| `ui-tests-shard` | `UI tests shard (<name>)` | `macos-26`、60分、`fail-fast: false` | checkout → Xcode 26 の選択 → XcodeGen → Simulator の選択 → `xcodebuild test ... -destination "id=$SIMULATOR_UDID" -resultBundlePath "$RUNNER_TEMP/ui-tests.xcresult" -retry-tests-on-failure -test-iterations 2 <classes> CODE_SIGNING_ALLOWED=NO` → `actions/upload-artifact@v4` で `ui-tests-xcresult-<name>` を常に保存（`if-no-files-found: warn`） |
| `ui-tests` | `UI tests on iOS Simulator` | `ubuntu-latest`、`needs: ui-tests-shard`、`if: always()` | checkout → `scripts/check-ui-test-classes.sh` → `needs.ui-tests-shard.result` が `success` であることを確認 |

Simulator の選択: `xcrun simctl list devices available -j` を `jq` で処理し、キーに `iOS` を含むランタイムを降順に並べ、名前が `iPhone` で始まる最初の端末の `udid` を `SIMULATOR_UDID` に入れる。見つからなければ `::error::No iPhone Simulator is available on this runner`。

### 6.3 シャード

| `matrix.name` | クラス |
|---|---|
| `service-selection` | `SubscriptionServiceSelectionUITests` |
| `audit-and-welcome` | `AccessibilityAuditUITests`、`FreshStartNavigationUITests`、`RecordedPaymentUITests` |
| `installment-and-entry` | `InstallmentRegistrationUITests`、`RegistrationEntryUITests` |
| `quick-subscription-and-home` | `SubscriptionQuickUITests`、`HomeCommitmentUITests`、`HistoryPaymentsUITests` |

クラスは `-only-testing:PersonalKakeiboUITests/<クラス>` で指定する。

### 6.4 `scripts/check-ui-test-classes.sh`

1. `Tests/UITests/*.swift` から `^(final )?class <名前>: XCTestCase` を抽出する。
2. `ci.yml` 全体から `PersonalKakeiboUITests/<名前>` を抽出する（シャードの `-only-testing:` と、除外一覧のコメントの両方が対象）。
3. クラスにあって `ci.yml` にないもの →「These UI test classes are in no CI shard and not in the not-run list of ci.yml:」で失敗。
4. `ci.yml` にあってクラスにないもの →「ci.yml names UI test classes that do not exist under Tests/UITests:」で失敗。
5. 両方なければ「All UI test classes are accounted for: <件数> classes.」。

UI テストのクラスを足したら、どれかのシャードに `-only-testing:` を足すか、除外一覧（コメントと README）に足す。

### 6.5 CI が保証しないこと

署名、実機、CloudKit、除外した4クラスの合格。これらは [実機確認手順](../device-validation.md) で確認し、[検証記録](../validation.md) に書く。

## 7. `main` の保護と `device-verified`

ruleset `main protection`（[検証記録](../validation.md)「`main` の保護（2026-11-29）」）:

| 規則 | 値 |
|---|---|
| PR | 必須（承認 0 件） |
| 必須チェック | `Package tests and Simulator build`、`UI tests on iOS Simulator`、`device-verified` |
| 最新化 | 必須（ベースの最新に追従） |
| 履歴 | 直線（squash マージのみ） |
| その他 | 強制 push と削除の禁止。バイパスなし（管理者にも適用） |

`device-verified` はコミットステータスで、人だけが付ける（自動処理は付けない）。手順（[CONTRIBUTING](../../CONTRIBUTING.md)「マージ前の実機確認」）:

1. PR のブランチを `main` の最新へ rebase し、CI の成功を確認する。
2. Mac から PR のブランチを実機に入れ、PR が触れた画面を確認する。除外4クラスのうち関係するものも実機で実行する。
3. 端末・OS・操作・未確認の項目を PR テンプレートの「受け入れ条件と検証結果」「未検証の項目」に書く。
4. 先頭コミットにステータスを付ける。

   ```sh
   sha=$(gh pr view <PR 番号> --json headRefOid --jq .headRefOid)
   gh api "repos/GooBitGitKome/personal-kakeibo/statuses/$sha" -f state=success -f context=device-verified -f description="実機で確認済み"
   ```

ステータスはコミットに付くため、コミットを足す・`main` に追従するとやり直す。アプリの動作を変えない PR（CI・文書だけ）には、管理者の了承のもと、説明を「実機確認の対象なし（ドキュメントのみ／CI の構成のみ）」として付ける（[検証記録](../validation.md)、PR #30・#36・#37・#39・#50）。

## 8. ブランチ・PR・リリース

### 8.1 ブランチと PR

- ブランチ名: `feature/<Issue番号>-<短い説明>`、`fix/<Issue番号>-<短い説明>`、`docs/<短い説明>`。
- PR は Issue を `関連: #12` の形で参照し、`Closes` / `Fixes` を使わない。Issue はリリース後に受け入れ条件を確認して人が閉じる。
- PR テンプレート（`.github/pull_request_template.md`）の欄: 関連 Issue、変更内容と設計意図、受け入れ条件と検証結果（表と実行コマンド）、未検証の項目、AI の利用（提案・生成した内容、人の採用・修正・却下と理由、品質の確認方法）、確認（秘密情報・実データ・個人の Xcode 状態を含めない、テストと資料の更新）。
- Issue テンプレート: `.github/ISSUE_TEMPLATE/bug.yml`、`feature.yml`。
- マージ後、リモートのブランチは自動削除（「Automatically delete head branches」）。ローカルは `git checkout main && git pull --ff-only && git branch -d <ブランチ>` と `git fetch --prune`。

### 8.2 リリースとタグ

[CONTRIBUTING](../../CONTRIBUTING.md)「リリース手順」、[ADR 0003](../decisions/0003-release-and-development-workflow.md)。

1. 対象 Issue の受け入れ条件と候補コミットを確認する。
2. 候補コミットをクリーンな環境にチェックアウトし、パッケージテストと署名なし Simulator ビルドを実行し、結果と未検証項目を [検証記録](../validation.md) に書く。
3. [CHANGELOG](../../CHANGELOG.md) に変更内容・検証した範囲・残課題を書く。
4. 人が承認したら、同名タグがローカルにも GitHub にもないことを確かめ、注釈付きタグ `vX.Y.Z` を作る。既存タグは動かさない。
5. タグを push し、リリースした版で動作を確認する。
6. 受け入れ条件を満たしたことを Issue に記録して閉じる。

CI はタグ作成・配布をしない。タグは「検証した範囲だけを示す基準点」で、署名・実機・CloudKit の検証や正式配布を意味しない。既存タグ: `v0.1.0`（`5dfca63`）、`v0.2.0`（`2e64adb`、PR #14 のマージ）、`v0.3.0`（リリース PR #17 のマージコミット）。

### 8.3 CHANGELOG の書き方

- [Keep a Changelog](https://keepachangelog.com/ja/1.1.0/) に倣う。リリース済みの変更と `[Unreleased]` だけを書き、計画は書かない（計画は [CONTRIBUTING](../../CONTRIBUTING.md) のバージョン計画）。
- リリースの節は `## [X.Y.Z] - YYYY-MM-DD <名前>`。節の先頭にタグが指すコミットを書き、「内容」「検証済みの範囲」「残課題」の小見出しを置く。
- 各項目に Issue へのリンクを付け、保存形式（DB・JSON バックアップの版）が変わるかどうかを明記する（例:「保存形式は変更なし」「JSON バックアップは v6」）。

## 9. OpenSpec の運用

| 項目 | 内容 |
|---|---|
| 設定 | `openspec/config.yaml`: `schema: spec-driven`、`skillsScope: project`。`context`・`rules`・`operations` は未設定（コメントの例だけ） |
| 現行仕様 | `openspec/specs/<capability>/spec.md`（14能力。[01 §4](01-system-overview.md)） |
| 変更 | `openspec/changes/<name>/`（`.openspec.yaml`、`proposal.md`、`design.md`、`tasks.md`、`specs/<capability>/spec.md` の差分）。完了後は `openspec/changes/archive/YYYY-MM-DD-<name>/` へ移す。現在、進行中の変更はなく、16件がアーカイブ済み |
| 流れ | propose（proposal・specs・design・tasks を作る）→ apply（tasks を実装）→ archive（差分仕様を `openspec/specs/` に統合して移動）。補助に explore・sync-specs・update-change |
| エージェント用スキル | `.agents/skills/openspec`、`openspec-propose`、`openspec-apply-change`、`openspec-archive-change`、`openspec-explore`、`openspec-sync-specs`、`openspec-update-change` |
| CLI | `openspec list`、`openspec status --change <変更名>`、`openspec validate --all`、`openspec archive <変更名> -y` |
| 開発ライフサイクルとの対応 | Issue → 要件（proposal・specs）→ 設計（design.md、重要な判断は ADR）→ 実装 → テスト → PR → レビュー → リリース → Issue 完了（[CONTRIBUTING](../../CONTRIBUTING.md)「開発ライフサイクル」） |

## 10. 設計決定（ADR）

`docs/decisions/`。

| ADR | 日付 | 決定 |
|---|---|---|
| [0001 初期実装の範囲](../decisions/0001-initial-foundation.md) | 2026-10-12 | Xcode 26.3・Swift 6.2.4。Domain と Application を Swift Package で分離。金額は `Int64` の正数、ASCII 数字列、オーバーフロー検出。月集計は半開区間 `Range<Date>`。重複カテゴリ ID はエラー |
| [0002 初回版の設計決定](../decisions/0002-first-implementation.md) | 2026-10-12 | iOS 17 以上、Asia/Tokyo・グレゴリオ暦、初期カテゴリ9件の固定 UUID、メモ1,000文字・カテゴリ名40文字、JSON・CSV の形式、復元の追加・上書きの意味、ファイル上限 50 MiB、層の分担、@Model の方針、CloudKit は識別子がある構成だけ、仮 Bundle ID |
| [0003 リリースと開発プロセス](../decisions/0003-release-and-development-workflow.md) | 2026-11-27 | バージョン計画、注釈付きタグの条件、開発の流れ、人と AI の役割、資料の置き場、CI の範囲（タグ・配布は自動化しない） |
| [0004 Team ID と公開済み履歴](../decisions/0004-team-id-and-published-history.md) | 2026-11-28 | Team ID を `Config/Signing.local.xcconfig` に分離、旧リポジトリを削除して個人情報を除いた履歴で作り直し、作者を `GooBitGitKome` と noreply に統一、`v0.1.0` を `5dfca63` に作り直し |

## 11. クリーンな Mac からのビルド手順

1. macOS に Xcode 26 系（文書の基準は 26.3、CI は最新の 26 系）を入れ、一度起動して追加コンポーネントと iOS Simulator のランタイムを入れる。`sudo xcode-select -s /Applications/Xcode.app/Contents/Developer`。
2. Homebrew で `brew install xcodegen`（CI と同じ）。OpenSpec を使うなら Node.js 22.20.0 以上も入れる。
3. リポジトリを新規クローンする（`.rollback/` などの Git 管理外フォルダーを持ち込まない）。
4. パッケージテストを実行する（§4.1）。失敗 0 を確認する。
5. `xcodegen generate` でプロジェクトとスキームを生成する。
6. 署名なしで Simulator 向けにビルドする。

   ```sh
   xcodebuild build -project PersonalKakeibo.xcodeproj -scheme PersonalKakeibo \
     -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO
   ```

7. UI テストを除外4クラス抜きで実行する（§5.1）。
8. 実機で動かす場合:
   1. `cp Config/Signing.local.xcconfig.example Config/Signing.local.xcconfig` で作り、`YOURTEAMID` を自分の Team ID に書き換える。
   2. `project.yml` の `KAKEIBO_BUNDLE_ID` と `KAKEIBO_APP_GROUP` を、自分のアカウントで登録できる値に変える（アプリと Widget の App Group を一致させる）。
   3. `xcodegen generate` → Xcode でスキーム `PersonalKakeibo` と端末を選んで実行する。
   4. 除外4クラスは §5.1 の `-only-testing:` で、テスト用の端末で実行する。
9. iCloud 同期を試す場合は、[02 §7.3](02-architecture.md) の手順で `python3 scripts/configure_cloud.py --team … --bundle … --container …` → `xcodegen generate --spec project-cloud.yml`。Xcode でプロビジョニングプロファイルと iCloud Container を確認する。
10. OpenSpec を使う場合は、`openspec` CLI を入れて `openspec list`。

## 未確定・コードから読めない事項

- 採用する Xcode のバージョンの固定。文書は 26.3、CI は実行時の最新 26 系、検証記録には 26.6・27.2 があり、一本化されていない。XcodeGen のバージョンも固定していない。
- `KAKEIBO_INLINE_WIDGET_TESTING` を有効にするビルド設定（`project.yml` にも CI にもない）。
- アプリの表示バージョンの更新手順。CONTRIBUTING は「`project.yml` を更新」と書くが、`project.yml` にバージョンの設定はなく、`Info.plist` に `1.0` / `1` が直書き。
- （解消）文書だけの PR に `device-verified` を付ける運用は、管理者の了承で決まっている（上記）。
- OpenSpec CLI のバージョンを固定する仕組み（`package.json` など）は `main` にない。
- コミット済みの `project.pbxproj` と `xcodegen generate` の結果の一致は未確認（[CHANGELOG](../../CHANGELOG.md) の残課題）。

## 関連

- [README（この文書群の入口）](README.md)
- [01 システム概要](01-system-overview.md)
- [02 アーキテクチャ](02-architecture.md)
- [03 ドメインモデル](03-domain-model.md)
- [04 業務規則](04-business-rules.md)
- [05 永続化とバックアップ](05-persistence-and-backup.md)
- [06 ユースケース](06-use-cases.md)
- [07 画面と画面遷移](07-screens-and-navigation.md)
- [08 Widget と通知](08-widget-and-notifications.md)
- [09 エラーとメッセージ](09-errors-and-messages.md)
- [11 トレーサビリティ](11-traceability.md)
