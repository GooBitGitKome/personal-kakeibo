# 02 アーキテクチャ

## この文書の範囲

ターゲットとモジュールの構成、依存関係、層の規則、並行性、状態の流れ（`KakeiboViewModel` と再読込の周期）、エンタイトルメント・識別子・Info.plist・プライバシーマニフェスト・アセットを定義する。
データの保存形式とストアの詳細は [05 永続化とバックアップ](05-persistence-and-backup.md)、Widget と通知の挙動は [08](08-widget-and-notifications.md)、ビルド手順は [10](10-build-test-ci-release.md) に置く。
設計の出発点は [開発仕様 §2](../development-specification.md) と [ADR 0002](../decisions/0002-first-implementation.md)。

## 1. ビルド定義の二系統

同じソースを2つのビルド定義から使う。

| 定義 | 用途 | 含むもの |
|---|---|---|
| `project.yml`（XcodeGen） | アプリ・Widget・UI テストの Xcode プロジェクト `PersonalKakeibo.xcodeproj` を生成 | Domain・Application のフレームワーク、アプリ、Widget 拡張、UI テスト、スキーム `PersonalKakeibo` |
| `Package.swift`（SwiftPM、tools 6.0） | Mac 上の `swift test` | ライブラリ `PersonalKakeiboDomain`・`PersonalKakeiboApplication`、テスト `PersonalKakeiboDomainTests`・`PersistenceTests` |

補助の XcodeGen 定義 `project-buildcheck.yml`（署名設定・Asset Catalog・UI テストなし）と `project-localcheck.yml`（`LifeCostIntegration` をパッケージでなくフレームワークターゲットとして直接コンパイル）は、過去の検証で `/tmp` に確認用プロジェクトを生成するために使った（[検証記録](../validation.md)）。通常の開発では使わない。

## 2. ターゲットとモジュール

### 2.1 Xcode ターゲット（`project.yml`）

| ターゲット | 種類 | ソース | 依存 | Bundle ID |
|---|---|---|---|---|
| `PersonalKakeiboDomain` | framework | `PersonalKakeibo/Domain` | package `LifeCostIntegration` | `com.example.PersonalKakeibo.Domain` |
| `PersonalKakeiboApplication` | framework | `PersonalKakeibo/Application` | `PersonalKakeiboDomain`、`LifeCostIntegration` | `com.example.PersonalKakeibo.Application` |
| `PersonalKakeibo` | application | `PersonalKakeibo/App`、`PersonalKakeibo/Infrastructure`、`PersonalKakeibo/Presentation`、`PersonalKakeibo/WidgetSupport` | `KakeiboEntryWidget`（embed）、`LifeCostIntegration`、`PersonalKakeiboDomain`、`PersonalKakeiboApplication` | `$(KAKEIBO_BUNDLE_ID)` |
| `KakeiboEntryWidget` | app-extension（WidgetKit） | `PersonalKakeiboWidget`、`PersonalKakeibo/WidgetSupport`、`PersonalKakeibo/Infrastructure` | `PersonalKakeiboDomain`、`PersonalKakeiboApplication`、`LifeCostIntegration` | `$(KAKEIBO_BUNDLE_ID).Widget` |
| `PersonalKakeiboUITests` | bundle.ui-testing | `Tests/UITests` | `PersonalKakeibo` | `com.example.PersonalKakeiboUITests` |

- Infrastructure は共有フレームワークにせず、アプリと Widget 拡張の両方に**ソースとして**コンパイルする。Widget 拡張は `APPLICATION_EXTENSION_API_ONLY: YES`、`SKIP_INSTALL: YES`。
- スキーム `PersonalKakeibo`: build は `PersonalKakeibo`（all）、run・test・analyze は Debug、profile・archive は Release。test のターゲットは `PersonalKakeiboUITests` だけ（パッケージテストはスキームに入らない）。
- 共通設定: `SWIFT_VERSION: '6.0'`（Swift 6 言語モード）、`configFiles` は Debug・Release とも `Config/Signing.xcconfig`。
- `PersonalKakeibo/Features/` は空ディレクトリで、どのターゲットにも含まれない。

### 2.2 Swift パッケージ（`Package.swift`、`LocalPackages/`）

| パッケージ / ターゲット | 内容 | 依存 |
|---|---|---|
| `PersonalKakeiboDomain`（path `PersonalKakeibo/Domain`） | Domain 層 | `LifeCostIntegration` |
| `PersonalKakeiboApplication`（path `PersonalKakeibo/Application`） | Application 層 | `PersonalKakeiboDomain`、`LifeCostIntegration` |
| `PersonalKakeiboDomainTests`（path `Tests/PersonalKakeiboDomainTests`） | Domain の単体テスト | `PersonalKakeiboDomain` |
| `PersistenceTests`（path `.`） | 永続化・Use Case・ViewModel の結合テスト。`sources` に `PersonalKakeibo/Infrastructure`、`PersonalKakeibo/Presentation/KakeiboViewModel.swift`、`FinanceViewModel.swift`、`QuickExpenseViewModel.swift`、`Tests/PersistenceTests` を指定。`exclude` にアプリと Widget の `PrivacyInfo.xcprivacy` | `PersonalKakeiboDomain`、`PersonalKakeiboApplication`、`LifeCostIntegration` |
| `LocalPackages/LifeCostIntegration`（library `LifeCostIntegration`） | 旧 LifeCost の支払予定の形式（`PaymentRecord`、`PaymentExport`、`PaymentDates`、`CheckedMoney`、`IntegrationError`）と codec。Foundation だけに依存 | なし |
| `LocalPackages/LifeCostCore`（library `LifeCostDomain`） | 旧 LifeCost のモデル・エンジン | `LifeCostIntegration`。**どのターゲットからも参照されていない** |

`LifeCostIntegration` を参照するのは `PersonalKakeibo/Domain/IntegratedFinance.swift`（`ScheduledPayment.legacySource: PaymentRecord?`）、`PersonalKakeibo/Domain/LifeCostPayments.swift`、`PersonalKakeibo/Infrastructure/BackupFormat.swift` だけ。いずれも保存済みの旧データとバックアップの互換のため（[legacy-import-retirement](../../openspec/specs/legacy-import-retirement/spec.md)）。

### 2.3 依存関係図

```mermaid
graph TD
  LCI["LifeCostIntegration<br/>(LocalPackages, SwiftPM)"]
  LCC["LifeCostCore / LifeCostDomain<br/>(未参照)"]
  D["PersonalKakeiboDomain<br/>framework / SwiftPM library"]
  A["PersonalKakeiboApplication<br/>framework / SwiftPM library"]
  APP["PersonalKakeibo (app)<br/>App + Infrastructure + Presentation + WidgetSupport"]
  W["KakeiboEntryWidget (app-extension)<br/>PersonalKakeiboWidget + WidgetSupport + Infrastructure"]
  UIT["PersonalKakeiboUITests"]
  DT["PersonalKakeiboDomainTests (SwiftPM)"]
  PT["PersistenceTests (SwiftPM)<br/>Infrastructure + 3 ViewModel files + tests"]

  LCC -.-> LCI
  D --> LCI
  A --> D
  A --> LCI
  APP --> D
  APP --> A
  APP --> LCI
  APP -->|embed| W
  W --> D
  W --> A
  W --> LCI
  UIT --> APP
  DT --> D
  PT --> D
  PT --> A
  PT --> LCI
```

## 3. 層と規則

### 3.1 層の責務（コードの `import` から確認できる範囲）

| 層 | 場所 | import するもの | 責務 |
|---|---|---|---|
| Domain | `PersonalKakeibo/Domain/` | `Foundation`、`LifeCostIntegration` | 値型モデル（`Transaction`、`Category`、`Budget`、`FinanceState` ほか）、入力検証（`AmountValidator`）、計算・規則（`MonthlySummary`、`FinanceRules`、`InstallmentSchedule`、`BonusSchedule`、`Planning`、`CommitmentOverview`、`HistoryPayments`、`RecordLink`、`PaymentRevert`）、エラー（`KakeiboError`、`FinanceError`、`PaymentRevertRefusal`）、Repository プロトコル |
| Application | `PersonalKakeibo/Application/` | `Foundation`、`PersonalKakeiboDomain` | Use Case。`@MainActor public struct` で、Repository プロトコルを `any` 型で受け取る |
| Infrastructure | `PersonalKakeibo/Infrastructure/` | `SwiftData`、`CoreData`、`Combine`、`CloudKit`、`UserNotifications`、`WidgetKit`、`Darwin`、`OSLog`、`Observation`、Domain、Application | SwiftData の `@Model`（`StoredModels.swift`）とスキーマ移行、Repository 実装 `Store`、共有ストア `SharedStore`・`SharedStoreLock`、バックアップ形式 `BackupFormat`、端末設定 `DevicePreferences`、通知 `ReminderService`、iCloud 状態 `CloudAccount`、UI テスト用シナリオ `UITestScenario`、Widget 入力 `WidgetEntryStore.swift` |
| Presentation | `PersonalKakeibo/Presentation/` | `SwiftUI`、`Charts`、`UIKit`（`EntryControls.swift`、`NotificationSettingsView.swift` だけ）、`UniformTypeIdentifiers`、`Observation`、`OSLog`、Domain、Application | View と ViewModel（`KakeiboViewModel`、`FinanceViewModel.swift` の拡張、`QuickExpenseViewModel`） |
| App | `PersonalKakeibo/App/` | `SwiftUI`、`SwiftData`、`UIKit`、Domain | 起動・依存の組み立て（`PersonalKakeiboApp`、`AppDelegate`） |
| WidgetSupport | `PersonalKakeibo/WidgetSupport/` | `AppIntents`、Domain | アプリと Widget が共有する AppIntent（`EntryWidgetIntent`、`IgnoreWidgetTapIntent`） |
| Widget | `PersonalKakeiboWidget/` | `SwiftUI`、`WidgetKit`、`AppIntents`、Domain | `KakeiboWidgetBundle`、`EntryWidgetProvider`、Widget の View |

### 3.2 守る規則

1. Domain は UI・永続化・OS サービスに依存しない（`Foundation` と `LifeCostIntegration` 以外を import しない）。
2. Repository プロトコルは Domain に置く。すべて `@MainActor`。

   | プロトコル | 定義場所 | 操作 |
   |---|---|---|
   | `TransactionRepository` | `PersonalKakeibo/Domain/Repositories.swift` | `save`、`find(id:)`、`transactions(in:categoryId:)`（範囲は開始を含み終了を含まない）、`delete(id:)`、`allTransactions` |
   | `CategoryRepository` | 同上 | `allCategories`、`categories(type:)`、`save`、`reorder(ids:)`、`setArchived(id:archived:)` |
   | `BudgetRepository` | 同上 | `budget(monthKey:)`、`save`、`allBudgets` |
   | `BackupRepository` | 同上 | `snapshot()`、`apply(_:expecting:)`（検証済みスナップショットを1回の保存で適用）、`revertRecordedPayment(id:to:)` |
   | `PlanningRepository` | `PersonalKakeibo/Domain/Planning.swift` | `save(CategoryBudget)`、`save(RecurringPlan)`、`deletePlan(id:)`、`resolve(_:transaction:)` |
   | `WidgetEntryRepository` | `PersonalKakeibo/Domain/WidgetEntry.swift` | `performWidgetAction(_:value:sessionID:deviceID:now:)` |

   `BackupSnapshot`（`Repositories.swift`）は全データの値型の束で、`transactions`、`categories`、`budgets`、`categoryBudgets`、`recurringPlans`、`occurrences`、`importedPayments`、`lifeCostSettings`、`finance` を持つ。
3. Application の Use Case は Repository プロトコルだけを通して保存する。

   | Use Case | 受け取る Repository |
   |---|---|
   | `TransactionUseCases` | `TransactionRepository`、`CategoryRepository` |
   | `SettingsUseCases` | `CategoryRepository`、`BudgetRepository` |
   | `PlanningUseCases` | `PlanningRepository`、`CategoryRepository` |
   | `FinanceUseCases`（`RecordedPaymentUseCases.swift` の拡張を含む） | `BackupRepository`（スナップショットを読み、検証後に `apply` で書く） |
   | `WidgetEntryUseCases` | `WidgetEntryRepository` |

4. Infrastructure の `Store`（`PersonalKakeibo/Infrastructure/Store.swift`）が6つのプロトコルすべてを実装する唯一の実装。
5. View は `ModelContext` と Repository を直接操作しない。View は ViewModel のメソッドを呼ぶ。例外は `QuickExpenseView` が `SharedStore.open(isWidget: false)` で端末 ID を得て `QuickExpenseViewModel` を作る箇所（`PersonalKakeibo/Presentation/QuickExpenseView.swift`（`prepare`））。
6. `KakeiboViewModel.swift`・`FinanceViewModel.swift`・`QuickExpenseViewModel.swift` は SwiftUI・UIKit を import しない。`PersistenceTests` が macOS でこれらをコンパイルするため。同じ理由で `ReminderService` は `#if os(iOS)` の中にあり、`SharedStore` の WidgetKit 呼び出しは `#if canImport(WidgetKit)` で囲む。

## 4. 起動と依存の組み立て

`PersonalKakeibo/App/PersonalKakeiboApp.swift`（`PersonalKakeiboApp.start`、`AppDelegate`）。

1. `AppDelegate` が `ReminderService` を生成する（SwiftUI がストアを読む前に通知の delegate を登録し、コールドスタートの通知タップを保持するため）。Info.plist に `KakeiboCloudContainer` があるときだけ `registerForRemoteNotifications()` を呼ぶ。
2. 初回描画は `ProgressView("読み込み中…")`。その `.task` で `start()` を呼ぶ。
3. `start()`:
   - 起動引数 `-uiTestScenario <名前>`（UserDefaults キー `uiTestScenario`）があれば、`UITestScenario.makeStore(named:)` のメモリ上ストアと `UITestScenario.isolatedDefaults()` の専用 UserDefaults で `KakeiboViewModel` を作る（[10](10-build-test-ci-release.md)）。
   - なければ `SharedStore.open(isWidget: false)` で App Group の共有ストアを開き、`store.seed()` の後に `KakeiboViewModel(store:reminderService:)` を作る。
   - 失敗時は `startupError = error.localizedDescription`。画面は `ContentUnavailableView`（見出し「家計簿を開けません」、本文に `"\n既存データは削除していません。"` を付加、ボタン「再試行」で `start()` を再実行）。
4. 成功時は `ContentView(model:)`。`.fullScreenCover` で `QuickExpenseView` を出す（閉じたら `model.refresh()`）。
5. `.onOpenURL`: `QuickEntryRoute.matches(url)`（`personalkakeibo://quick-entry` だけ。大文字小文字を無視し、パス・クエリ・フラグメント・ユーザー・ポートがないこと）なら `quickEntryToken = UUID()` で画面を作り直して表示する。

## 5. 並行性

| 対象 | 方式 | 出典 |
|---|---|---|
| 言語モード | Swift 6（`SWIFT_VERSION: '6.0'`、`swift-tools-version: 6.0`）の厳格な並行性検査 | `project.yml`、`Package.swift` |
| Repository・Use Case・`Store` | すべて `@MainActor`。SwiftData の操作はメインアクター上 | `Repositories.swift`、`PersonalKakeibo/Application/*.swift`、`Store.swift` |
| ViewModel・端末設定・通知 | `@MainActor @Observable final class`（`KakeiboViewModel`、`QuickExpenseViewModel`、`DevicePreferences`、`ReminderService`） | 各ファイル |
| バックアップの入出力 | ファイル読み込み・エンコード・デコードは `Task.detached`。プレビュー計算と適用はメインアクター | `KakeiboViewModel.swift`（`exportData`、`previewImport`、`restore`） |
| 外部変更の通知 | `NSPersistentStoreRemoteChange` を Combine で購読。コールバックは `@Sendable` で、`Task { @MainActor in didChange?() }` で切り替える | `Store.swift`（`init`） |
| ストアの排他 | 操作ごとに新しい `ModelContext`（`autosaveEnabled = false`）を作り、`store.lock` に `flock(LOCK_EX | LOCK_NB)` を最大3秒、10ms 間隔で試行。取れなければ `StoreError.conflict` | `Store.swift`（`access`）、`PersonalKakeibo/Infrastructure/SharedStoreLock.swift`（`withLock`） |
| 保存 | `commit` で `beforeSave` → `context.save()`。失敗時は `context.rollback()` して再送出 | `Store.swift`（`commit`） |
| 通知の再登録 | 前回の `updateTask` を待ってから次を実行する直列化 | `ReminderService.swift`（`update`） |
| WidgetKit のコールバック | 完了ハンドラを `@unchecked Sendable` の `WidgetCompletion` で包み、メインアクターで呼ぶ | `PersonalKakeiboWidget/KakeiboEntryWidget.swift`（`WidgetCompletion`） |
| AppIntent | `perform()` から `await WidgetEntryRuntime.perform(...)`（`@MainActor`） | `PersonalKakeibo/WidgetSupport/EntryWidgetIntent.swift` |

## 6. 状態と画面更新の流れ

### 6.1 `KakeiboViewModel` の状態

`PersonalKakeibo/Presentation/KakeiboViewModel.swift`（`KakeiboViewModel`）。アプリ全体で1インスタンスを `ContentView` 以下に渡す（`@Bindable var model`）。

| 区分 | プロパティ | 初期値 | 意味 |
|---|---|---|---|
| 依存 | `store: Store`、`preferences: DevicePreferences`、`reminderService: any ReminderScheduling` | — | 注入 |
| データの写し | `transactions`、`categories`、`budgets`、`categoryBudgets`、`recurringPlans`、`occurrences`、`importedPayments`、`lifeCostSettings`、`finance: FinanceState` | 空 | `refresh()` で `store.displaySnapshot()` から置き換える |
| 計算結果 | `summary: MonthlySummary?`、`effective: EffectiveMonth?`、`duplicateWarning` | `nil` / `false` | `refresh()` で再計算 |
| 読込状態 | `hasLoadedSnapshot` | `false` | 初回の `refresh()` 成功で `true`。初回案内の判定に使う |
| ナビゲーション | `selectedTab`（0 入力、1 履歴、2 ホーム、3 管理、4 設定）、`managementPath: [ManagementDestination]`、`registration: RegistrationRoute?`、`contractFilter: ContractFilter` | `0`、`[]`、`nil`、`.all` | `ContentView` の `TabView`・`NavigationStack(path:)`・`.sheet(item:)` に束縛 |
| 対象月 | `month: Month` | 現在月 | 履歴・ホームの表示月。`moveMonth(_:)`、`selectMonth(_:)` で変えて `refresh()` |
| 入力フォーム | `type`（`.expense`）、`amount`（`""`）、`categoryId`、`date`（`Date()`）、`memo`（`""`）、`isSavingsEligible`（`false`）、`selectedAccountId`、`isSaving`（`false`） | 括弧内 | 入力タブの状態 |
| 結果表示 | `error: String?`、`message: String?` | `nil` | `error` は `ContentView` のアラート「操作できませんでした」（ボタン「閉じる」）で表示 |

### 6.2 再読込 `refresh()` の手順

1. `FinanceUseCases.ensurePayments(through:)` で、`max(month.start, 現在月の start)` の月から13か月後の月初までの支払予定を生成する。
2. `FinanceUseCases.recordAutomaticSubscriptions()` を実行する。失敗しても続行し、`error = "自動確定できませんでした：" + 説明`。
3. `store.displaySnapshot()` を読み、`duplicateWarning = store.hasLogicalDuplicates`、`BackupFormat.validate(snapshot)` で検証する。
4. 取引を `occurredAt` 降順 → `createdAt` 降順 → `id.uuidString` 昇順で並べる。
5. 選択中の支払元がない、またはアーカイブ済みなら `selectedAccountId = nil`。
6. 端末の初期ジャンルが存在しない・区分が違う・アーカイブ済みなら解除し、入力中のジャンルが選択肢になければ `selectDefaultCategory()`。
7. `updateNotifications()` で通知を再登録する。
8. `summary = MonthlySummary.calculate(transactions, in: month.range, refunds:)`、`effective = FinanceRules.effectiveMonth(finance, month:)`。
9. `hasLoadedSnapshot = true`、`SharedStore.reloadWidgets()`（`KakeiboEntryWidget` と `KakeiboInlineEntryWidget` の timeline を再読込し、App Group の UserDefaults に `defaultExpense` を写す）。
10. 例外時は `summary = nil`、`effective = nil`、`error = 説明`。

### 6.3 再読込の契機

| 契機 | 出典 |
|---|---|
| `KakeiboViewModel.init` | `KakeiboViewModel.swift` |
| `store.didChange`（`NSPersistentStoreRemoteChange` による他プロセス・同期の変更） | `Store.swift`（`init`）、`KakeiboViewModel.init` |
| `scenePhase` が `.active` になったとき | `ContentView.swift`（`ContentView.body`） |
| `perform { }` の成功後（ローカルの書き込みは保存後に明示的に再読込する） | `KakeiboViewModel.perform` |
| 月の移動・選択 | `moveMonth`、`selectMonth` |
| 全画面入力を閉じたとき、全画面入力で保存・取消したとき | `PersonalKakeiboApp.body`、`QuickExpenseView.prepare` |
| 通知のタップ（`openReminders()` が `selectedTab = 3`、`managementPath = [.reminders]` にしてから再読込） | `KakeiboViewModel.openReminders`、`ReminderService.userNotificationCenter(_:didReceive:...)` |

ポーリングや独自の同期処理はない。

## 7. 識別子・署名・エンタイトルメント

### 7.1 ビルド設定の変数

| 変数 | 既定値 | 定義 | 使う場所 |
|---|---|---|---|
| `KAKEIBO_BUNDLE_ID` | `com.example.PersonalKakeibo` | `project.yml`（`settings.base`） | アプリの `PRODUCT_BUNDLE_IDENTIFIER`、Widget は `$(KAKEIBO_BUNDLE_ID).Widget` |
| `KAKEIBO_APP_GROUP` | `group.com.example.PersonalKakeibo.shared` | `project.yml`（`settings.base`） | 両エンタイトルメントの `com.apple.security.application-groups`、両 Info.plist の `KakeiboAppGroup` |
| `DEVELOPMENT_TEAM` | 空 | `Config/Signing.xcconfig`。`#include? "Signing.local.xcconfig"` で上書き（Git 管理外） | 署名（[10](10-build-test-ci-release.md)） |

`SharedStore.groupID` は Info.plist の `KakeiboAppGroup` を読み、なければ `group.com.example.PersonalKakeibo.shared` を使う（`PersonalKakeibo/Infrastructure/SharedStore.swift`）。

### 7.2 エンタイトルメント（標準構成）

| ファイル | キー | 値 |
|---|---|---|
| `PersonalKakeibo/App/App.entitlements` | `com.apple.security.application-groups` | `[$(KAKEIBO_APP_GROUP)]` |
| `PersonalKakeiboWidget/Widget.entitlements` | `com.apple.security.application-groups` | `[$(KAKEIBO_APP_GROUP)]` |

アプリと Widget が同じ App Group を持つことが、共有ストア（App Group コンテナ内の `Kakeibo/shared.store`）を開く前提。持たないと `SharedStoreError.unavailable`「共有保存領域を開けません。アプリの署名設定を確認してください。」。

### 7.3 CloudKit 構成（任意）

`scripts/configure_cloud.py --team <10文字> --bundle <登録済み ID> --container iCloud.<…>` が次を生成する（README「iCloud構成」）。

| 生成物 | 内容 |
|---|---|
| `PersonalKakeibo/App/Cloud.entitlements` | `com.apple.developer.icloud-container-identifiers: [<container>]`、`com.apple.developer.icloud-services: [CloudKit]`、`aps-environment: development`、`com.apple.security.application-groups: [group.<bundle>.shared]` |
| `PersonalKakeiboWidget/Cloud.entitlements` | 上から `aps-environment` を除いたもの |
| `Config/Signing.local.xcconfig` | `DEVELOPMENT_TEAM = <team>` |
| `project-cloud.yml` | `project.yml` の写しで、`KAKEIBO_BUNDLE_ID`・`KAKEIBO_APP_GROUP` を置換、エンタイトルメントを `Cloud.entitlements` に差し替え、両ターゲットの Info に `KakeiboCloudContainer: <container>` を追加、アプリに `INFOPLIST_KEY_UIBackgroundModes: [remote-notification]` を追加 |

検証規則: `--team` は `[A-Z0-9]{10}`、`--bundle` は `[A-Za-z0-9.-]+` で `com.example.` 始まりを拒否、`--container` は `iCloud\.[A-Za-z0-9.-]+`。生成後に `xcodegen generate --spec project-cloud.yml`。

コードの分岐: Info.plist の `KakeiboCloudContainer` があれば、`SharedStore.open` が `ModelConfiguration(cloudKitDatabase: .private(<container>))` を使い、`AppDelegate` がリモート通知を登録し、`CloudAccount.description()` が `CKContainer.accountStatus()` を表示する。なければ `cloudKitDatabase: .none` で端末内保存。共有ストアの準備済みマーカー `ready.json` に記録したコンテナとアプリの設定が違うと `SharedStoreError.inconsistent`（[05](05-persistence-and-backup.md)）。

## 8. Info.plist

| キー | アプリ | Widget | 出典 |
|---|---|---|---|
| `CFBundleDisplayName` | `家計簿` | `支出を登録` | `project.yml`（`INFOPLIST_KEY_CFBundleDisplayName`） |
| `CFBundleShortVersionString` / `CFBundleVersion` | `1.0` / `1` | `1.0` / `1` | `PersonalKakeibo/App/Info.plist`、`PersonalKakeiboWidget/Info.plist` |
| `CFBundlePackageType` | `APPL` | `XPC!` | 同上 |
| `KakeiboAppGroup` | `$(KAKEIBO_APP_GROUP)` | `$(KAKEIBO_APP_GROUP)` | `project.yml`（`info.properties`、`INFOPLIST_KEY_KakeiboAppGroup`） |
| `KakeiboCloudContainer` | CloudKit 構成のときだけ | CloudKit 構成のときだけ | `scripts/configure_cloud.py` |
| `CFBundleURLTypes` | `CFBundleURLName: quick-entry`、`CFBundleURLSchemes: [personalkakeibo]` | — | `project.yml` |
| `NSExtension.NSExtensionPointIdentifier` | — | `com.apple.widgetkit-extension` | `project.yml` |
| `UILaunchScreen` / `UIApplicationSceneManifest` | 自動生成（`_Generation: YES`） | — | `project.yml` |
| `UISupportedInterfaceOrientations` | [01 §3](01-system-overview.md) 参照 | — | `project.yml` |
| `UIBackgroundModes` | CloudKit 構成のときだけ `remote-notification` | — | `scripts/configure_cloud.py` |

通知の利用目的文字列などの追加の用途説明キーはない（通知は `UNUserNotificationCenter.requestAuthorization` で許可を求め、Info.plist のキーは不要）。

## 9. プライバシーマニフェスト

`PersonalKakeibo/App/PrivacyInfo.xcprivacy` と `PersonalKakeiboWidget/PrivacyInfo.xcprivacy` は同一内容。

| キー | 値 |
|---|---|
| `NSPrivacyTracking` | `false` |
| `NSPrivacyCollectedDataTypes` | 空配列 |
| `NSPrivacyAccessedAPITypes` | `NSPrivacyAccessedAPICategoryUserDefaults`、理由 `CA92.1`（アプリ自身の設定）と `1C8F.1`（App Group 内の共有） |

`NSPrivacyTrackingDomains` はない。SwiftPM の `PersistenceTests` は2つのマニフェストを `exclude` する（同名リソースの重複で失敗するため。[CHANGELOG 0.1.0](../../CHANGELOG.md)）。

## 10. アセット

`PersonalKakeibo/App/Assets.xcassets`。`ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon`、`ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME: AccentColor`（`project.yml`）。

| アセット | 値 |
|---|---|
| `AccentColor`（ライト） | sRGB `red 0.000, green 0.400, blue 0.839, alpha 1.000`（`#0066D6`、白地で約 5.4:1） |
| `AccentColor`（ダーク、`luminosity: dark`） | sRGB `red 0.039, green 0.522, blue 1.000, alpha 1.000`（`#0A85FF`） |
| `AppIcon` | `AppIcon.png` 1枚（`idiom: universal`、`platform: ios`、`1024x1024`） |

AppIcon は `scripts/make_icon.swift`（AppKit）で生成した。背景色 `NSColor(calibratedRed: 0.05, green: 0.35, blue: 0.40)`、中央に直径744pt（原点 140,140）の白い円、文字「¥」（システムフォント 520pt semibold、背景と同じ色）を中央に描画する。

Widget の View はアクセントカラーでなく `.blue` を直接使う（`PersonalKakeiboWidget/KakeiboEntryWidget.swift`（`QuickEntryLauncherView`））。Widget 拡張には Asset Catalog がない。

## 未確定・コードから読めない事項

- `LocalPackages/LifeCostCore` を残している理由（どのターゲットからも参照されない）。
- フレームワーク `PersonalKakeiboDomain`・`PersonalKakeiboApplication` を Widget 拡張へ埋め込む方式は XcodeGen の既定に任せており、`project.yml` に明示がない。
- 実在の Bundle ID・App Group・CloudKit Container は未設定。CloudKit 構成の2台同期は未検証（[README](../../README.md)「iCloud構成」、[検証記録](../validation.md)）。
- コミット済みの `project.pbxproj` と `xcodegen generate` の結果の一致は未確認（[CHANGELOG 0.2.0・0.3.0](../../CHANGELOG.md) の残課題）。

## 関連

- [README（この文書群の入口）](README.md)
- [01 システム概要](01-system-overview.md)
- [03 ドメインモデル](03-domain-model.md)
- [04 業務規則](04-business-rules.md)
- [05 永続化とバックアップ](05-persistence-and-backup.md)
- [06 ユースケース](06-use-cases.md)
- [07 画面と画面遷移](07-screens-and-navigation.md)
- [08 Widget と通知](08-widget-and-notifications.md)
- [09 エラーとメッセージ](09-errors-and-messages.md)
- [10 ビルド・テスト・CI・リリース](10-build-test-ci-release.md)
- [11 トレーサビリティ](11-traceability.md)
