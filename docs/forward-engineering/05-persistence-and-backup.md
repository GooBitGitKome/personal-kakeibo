# 永続化とバックアップ

この文書の範囲: SwiftData のスキーマと移行、各 `Stored*` モデルへのドメイン値の格納方法、App Group 上の共有ストアとプロセス間ロック、`Store` のトランザクション手順、論理重複の扱い、CloudKit 構成、端末設定（`UserDefaults`）、UI テスト用メモリストアを定める。後半で JSON バックアップ形式（全 `schemaVersion`）、CSV 出力、復元プレビューと適用を定める。
業務上の検証規則（`FinanceRules.validate` の各制限など）は [04-business-rules.md](04-business-rules.md)、各操作が何を書き換えるかは [06-use-cases.md](06-use-cases.md) を参照する。

---

## 1 全体像

| 層 | 実体 | 定義 |
| --- | --- | --- |
| 物理ストア | SwiftData（SQLite）ファイル `shared.store` | `PersonalKakeibo/Infrastructure/SharedStore.swift`（`SharedStore.open`） |
| 行モデル | `@Model` クラス 9 種 | `PersonalKakeibo/Infrastructure/StoredModels.swift` |
| リポジトリ実装 | `Store`（`TransactionRepository` ほか 6 プロトコルに準拠、`@MainActor`） | `PersonalKakeibo/Infrastructure/Store.swift`（`Store`）, `PersonalKakeibo/Infrastructure/WidgetEntryStore.swift` |
| 論理スナップショット | `BackupSnapshot`（全家計データの値型集合） | `PersonalKakeibo/Domain/Repositories.swift`（`BackupSnapshot`） |
| バックアップ | JSON（`BackupFile`）・CSV | `PersonalKakeibo/Infrastructure/BackupFormat.swift`（`BackupFormat`） |

設計上の要点:

- SwiftData のリレーションシップは使わない。参照はすべて UUID 値で持つ。`@Attribute(.unique)` も使わない（CloudKit 互換のため。全属性に既定値がある）。
- 取引・カテゴリ・月予算は列として保存する。それ以外（計画・LifeCost 由来データ・統合家計 `FinanceState`・Widget 状態）は JSON を `Data` 列（`payload`）に格納する。
- 書き込みは「スナップショットを読む → 値型で変更 → 検証 → `Store.apply` で 1 回保存」が基本形（[06-use-cases.md](06-use-cases.md) の `FinanceUseCases.apply`）。

---

## 2 SwiftData スキーマ

### 2.1 バージョンスキーマと移行計画

定義: `PersonalKakeibo/Infrastructure/StoredModels.swift`（`KakeiboSchemaV1`〜`KakeiboSchemaV4`, `KakeiboSchema`, `KakeiboMigrationPlan`, `KakeiboLegacyMigrationPlan`）

| スキーマ型 | `versionIdentifier` | 含むモデル（前版との差分） |
| --- | --- | --- |
| `KakeiboSchemaV1` | 1.0.0 | `StoredTransaction`, `StoredCategory`, `StoredBudget` |
| `KakeiboSchemaV2` | 2.0.0 | V1 + `StoredPlanningRecord` |
| `KakeiboSchemaV3` | 3.0.0 | V2 + `StoredLifeCostPayment`, `StoredLifeCostSetting`, `StoredSavingsFlag` |
| `KakeiboSchemaV4` | 4.0.0 | V3 + `StoredFinanceState` |
| `KakeiboSchema`（現行） | 5.0.0 | V4 + `StoredWidgetEntry` |

- `KakeiboMigrationPlan.schemas` = `[V1, V2, V3, V4, KakeiboSchema]`。`stages` は V1→V2→V3→V4→現行の 4 段で、すべて `.lightweight`。カスタム移行はない。
- `KakeiboLegacyMigrationPlan` は上記の最後の 1 段を除いたもの（V1〜V4）。App Group 移行前の旧ストア（V4 まで）を開くためだけに使う（§4.3）。
- 各バージョンは同じ Swift クラスを参照する（版ごとの凍結コピーを持たない）。最初の 3 エンティティは軽量移行のため名前と属性を変えない。貯蓄対象フラグを別エンティティ `StoredSavingsFlag` にしたのは、v1/v2 の `StoredTransaction` のスキーマチェックサムを保つためである（コード内コメント）。
- 再実装時の制約: 既存エンティティの属性の追加・変更はしない。新しいデータは新エンティティか JSON ペイロード内の Optional フィールドとして追加する。

### 2.2 行モデル

定義: `PersonalKakeibo/Infrastructure/StoredModels.swift`

#### `StoredTransaction`（取引 1 件 = 1 行）

| 属性 | 型 | 既定値 | ドメイン値 `Transaction` との対応 |
| --- | --- | --- | --- |
| `id` | `UUID` | `UUID()` | `id` |
| `typeRaw` | `String` | `"expense"` | `type.rawValue`（`income` / `expense`） |
| `amount` | `Int64` | `1` | `amount`（円、正の整数） |
| `categoryId` | `UUID` | `UUID()` | `categoryId` |
| `occurredAt` | `Date` | `Date()` | `occurredAt` |
| `memo` | `String` | `""` | `memo` |
| `sourceRaw` | `String` | `"manual"` | `source.rawValue`（`manual` / `receipt` / `recurring` / `lifecost`） |
| `createdAt` / `updatedAt` | `Date` | `Date()` | 同名 |

- `value()` は `typeRaw`・`sourceRaw` が未知値なら `StoreError.invalidData` を投げる。
- `Transaction.isSavingsEligible` は列を持たない。`StoredSavingsFlag` から結合する（下記）。

#### `StoredSavingsFlag`

| 属性 | 型 | 既定値 |
| --- | --- | --- |
| `transactionId` | `UUID` | `UUID()` |
| `isSavingsEligible` | `Bool` | `false` |

- 取引 ID ごとに最大 1 行。2 行以上あれば読み込み時に `KakeiboError.duplicateID`（`Store.allTransactions`）、復元時に `StoreError.invalidData`（`Store.apply`）。
- 行がない取引は `isSavingsEligible == false`。新規作成は値が `true` のときだけ行を作る。既存行は値を上書きする（`false` でも行は残す）。取引削除時に行も削除する。

#### `StoredCategory`

| 属性 | 型 | 既定値 | 対応 |
| --- | --- | --- | --- |
| `id` | `UUID` | `UUID()` | `id` |
| `name` | `String` | `""` | `name`（1〜40 文字、前後空白除去後に空不可） |
| `typeRaw` | `String` | `"expense"` | `type.rawValue` |
| `sortOrder` | `Int` | `0` | `sortOrder` |
| `isArchived` | `Bool` | `false` | `isArchived` |
| `createdAt` / `updatedAt` | `Date` | `Date()` | 同名 |

#### `StoredBudget`（月間予算）

| 属性 | 型 | 既定値 | 対応 |
| --- | --- | --- | --- |
| `id` | `UUID` | `UUID()` | `id` |
| `monthKey` | `String` | `""` | `monthKey`（`"YYYY-MM"`、年 0001〜9999） |
| `amount` | `Int64` | `1` | `amount`（> 0） |
| `createdAt` / `updatedAt` | `Date` | `Date()` | 同名 |

#### `StoredPlanningRecord`（計画系の汎用行）

| 属性 | 型 | 既定値 | 内容 |
| --- | --- | --- | --- |
| `id` | `UUID` | `UUID()` | ペイロード値の `id` と一致必須 |
| `kind` | `String` | `""` | `"categoryBudget"` / `"recurringPlan"` / `"occurrence"` のいずれか |
| `payload` | `Data` | 空 | `CategoryBudget` / `RecurringPlan` / `PlanOccurrence` の JSON |
| `updatedAt` | `Date` | `Date()` | ペイロード値の `updatedAt` を写す |

- 読み込み（`Store.decodePlanning`）は、上記 3 種以外の `kind` が 1 行でもあれば `StoreError.invalidData`、`payload` の `id` と行の `id` が違えば `StoreError.invalidData`。
- 書き込み（`Store.upsertPlanning`）は同じ `id` の行が 2 行以上で `KakeiboError.duplicateID`、既存行の `kind` が違えば `StoreError.conflict`。

#### `StoredLifeCostPayment` / `StoredLifeCostSetting`

| 属性 | 型 | 内容 |
| --- | --- | --- |
| `id` | `UUID` | ペイロードの `id` と一致必須（不一致は `StoreError.invalidData`） |
| `payload` | `Data` | `ImportedPayment` / `LifeCostSetting` の JSON |

旧 LifeCost 連携で取り込んだデータの保持用。新規取り込みは廃止済み（[legacy-import-retirement](../../openspec/specs/legacy-import-retirement/spec.md)）。保持・バックアップ・復元の対象には残る。

#### `StoredFinanceState`（統合家計の全体を 1 行に格納）

| 属性 | 型 | 内容 |
| --- | --- | --- |
| `id` | `UUID` | 常に固定値 `8F0C6401-6B5D-4DFE-A8DA-72222CC94A38`（`StoredFinanceState.fixedID`） |
| `payload` | `Data` | `FinanceState` 全体の JSON（口座・記帳・契約・支払予定・所有物・修理・返金・`importedDatasetIds`） |

- 0 行または 1 行。0 行なら空の `FinanceState()` とみなす。2 行以上は `KakeiboError.duplicateID`（`Store.snapshot` ほか）または `StoreError.conflict`（Widget 経路 `readWidgetFinance`）。
- `value()` は `id != fixedID` なら `FinanceError.invalid`。
- 変更はペイロード全体の置き換え（部分更新はない）。

#### `StoredWidgetEntry`

| 属性 | 型 | 内容 |
| --- | --- | --- |
| `deviceID` | `UUID` | `ready.json` の `deviceID`（インストールごと） |
| `payload` | `Data` | `WidgetEntryState` の JSON |

端末ごとの Widget 入力下書きと確定の控え。バックアップには含めない（`Store.snapshot` が読まない）。状態遷移は [08-widget-and-notifications.md](08-widget-and-notifications.md)。

### 2.3 JSON ペイロードの符号化

`payload` 列はすべて既定設定の `JSONEncoder()` / `JSONDecoder()` で符号化する（`StoredModels.swift`、`Store.upsertPlanning`、`Store.delete` ほか）。互換実装は次を守る。

| 項目 | 規則 |
| --- | --- |
| `Date` | 既定の `.deferredToDate`。2001-01-01T00:00:00Z からの秒数を JSON 数値（小数可）で表す。バックアップ JSON の日付形式（§8.3）とは異なる |
| `UUID` | 大文字ハイフン区切り文字列（`uuidString`） |
| `Int64` | JSON 整数 |
| enum | `rawValue` 文字列（例: `AccountKind` は `cash` / `bank` / `creditCard` / `loan`） |
| Optional | `nil` のキーは出力しない。読み込み時はキー欠落・`null` を `nil` とする |
| キー順 | 指定なし（ソートしない） |

後方互換は「新フィールドは Optional で追加する」ことで保つ。例: `FinanceContract.totalPayment` / `bonusMonths` / `bonusAmount` / `automaticallyRecordPayment`、`ScheduledPayment.plannedPrincipal` / `plannedInterest` は古いペイロードでは欠落し `nil` になる（`PersonalKakeibo/Domain/IntegratedFinance.swift`）。`Transaction` は独自 `init(from:)` で `isSavingsEligible` の欠落を `false` とする（`PersonalKakeibo/Domain/Models.swift`（`Transaction.init(from:)`））。

---

## 3 `Store` のトランザクション手順

定義: `PersonalKakeibo/Infrastructure/Store.swift`（`Store`）

### 3.1 `access` — ロックと新しいコンテキスト

- すべての公開読み書きは `access { … }` の中で実行する。
- 最外の `access` は `SharedStoreLock.withLock(at: lockURL)` を取り、新しい `ModelContext(container)`（`autosaveEnabled = false`）を `operationContext` に設定して本体を実行し、終了時に外す。
- 入れ子の `access` はロックもコンテキストも取り直さない（`operationContext != nil` ならそのまま実行）。1 操作内の読み取りと保存は同じコンテキストで行われる。
- `lockURL == nil`（UI テスト・単体テスト・共有ストア準備中）でもコンテキストの作り直しは行う。ロックだけ省略する。
- `context` プロパティは `operationContext ?? container.mainContext`。

### 3.2 `commit` — 1 回の保存

`commit(_ operation:)` は `operation()` → `beforeSave()` → `context.save()` を行う。どこかで失敗すれば `context.rollback()` して再送出する。`beforeSave` はテストが保存失敗を注入するためのフックで、本番では空。

### 3.3 `apply(_:expecting:)` — スナップショットの一括適用

アプリのほぼすべての家計データ変更が通る。手順:

1. `BackupFormat.equivalent(self.snapshot(), current)` でなければ `StoreError.changed`（楽観的同時実行制御。呼び出し側が読んだ時点から変わっていないこと）。
2. `BackupFormat.validate(current)`、`BackupFormat.validate(snapshot)`（§8.6）。
3. 部分集合検査: 次の各コレクションで、`current` の ID 集合が `snapshot` の ID 集合の部分集合でなければ `StoreError.invalidData`。
   - `transactions`, `categories`, `budgets`, `categoryBudgets`, `recurringPlans`, `occurrences`, `importedPayments`, `lifeCostSettings`
   - `finance.accounts`, `finance.contracts`, `finance.payments`, `finance.assets`, `finance.repairs`, `finance.refunds`
   - **`finance.postings` は対象外**（記帳は `apply` で削除できる。取引の口座変更や支払記録の修正で使う）。
4. `current.importedPayments` のうち `status == .recorded` の各件について、`snapshot` 側に同じ `id` があり、`status == .recorded`、`transactionId` と `key` が同じでなければ `StoreError.conflict`。
5. `current.categories` の各件について、`snapshot` 側の同じ ID の `type` が違えば `KakeiboError.categoryTypeMismatch`。
6. 専用の `ModelContext`（`isolated`、autosave 無効）で upsert する。
   - カテゴリ・取引・月予算は `id` で既存行を `update`、なければ `insert`。取引は貯蓄フラグ行も上書き／`true` のとき新規作成。
   - 計画系 3 種は `upsertPlanning`。LifeCost 2 種は `payload` を上書き／新規作成。
   - `StoredFinanceState` は 1 行の `payload` を `snapshot.finance` で置き換える（なければ作成）。
   - 行の削除は一切しない。
7. `beforeSave()` → `isolated.save()`。失敗時は `isolated.rollback()` して再送出。

結果として `apply` では取引・カテゴリ・予算・計画・契約・支払予定などは消せない。取引の削除は `delete(id:)`、支払記録の取消は `revertRecordedPayment` が別途担う。

### 3.4 その他の書き込み操作

| メソッド | 事前検査（失敗時のエラー） | 保存内容 |
| --- | --- | --- |
| `save(_: Transaction)` | `memo.count <= 1000`（`StoreError.invalidData`）、同 ID カテゴリ 2 件以上（`duplicateID`）、`AmountValidator.validate`（前値付き）、同 ID 行 2 件以上（`duplicateID`） | 取引行 upsert と貯蓄フラグを `commit` |
| `save(_: Category)` | 名前空白のみ・41 文字以上（`invalidCategoryName`）、同 ID 2 行以上（`duplicateID`）、既存行と `type` 不一致（`categoryTypeMismatch`） | カテゴリ行 upsert |
| `save(_: Budget)` | `Month(key:)` 不正（`invalidMonth`）、`amount <= 0`（`invalidAmount`）、`id` または `monthKey` 一致行 2 行以上（`duplicateID`） | 一致行（`id` か `monthKey`）を更新、なければ作成 |
| `save(_: CategoryBudget)` / `save(_: RecurringPlan)` | 現スナップショットに差し替えた結果を `BackupFormat.validate` | 計画行 upsert |
| `delete(id:)` | 下記 | 取引行・貯蓄フラグ削除と `FinanceState` 更新を 1 回の `commit` |
| `revertRecordedPayment(id:to:)` | 下記 | 取引行・貯蓄フラグ削除と `FinanceState` 更新を 1 回の `commit` |
| `reorder(ids:)` | `ids` 重複（`duplicateID`）、各 ID がちょうど 1 行でない（`duplicateID`） | `sortOrder = 配列位置`、`updatedAt = Date()` を 1 回の `commit` |
| `setArchived(id:archived:)` | 該当がちょうど 1 件でない（`duplicateID`。0 件も同じ） | `isArchived`・`updatedAt` を更新し `save(_: Category)` |
| `deletePlan(id:)` | なし | `kind == "recurringPlan"` の該当行と、その計画の `occurrence` 行を削除。取引は残す |
| `resolve(_:transaction:)` | [06-use-cases.md](06-use-cases.md) の `PlanningUseCases.record` / `skip` を参照 | 取引行挿入と `occurrence` 行を 1 回の `commit` |
| `seed()` | なし | 初期カテゴリの不足分だけを専用コンテキストで挿入（§3.7） |

#### `delete(id:)`

1. 取引行（同 ID 2 行以上は `duplicateID`）、貯蓄フラグ行、`StoredFinanceState`（2 行以上は `duplicateID`）を読む。
2. `finance.refunds` に `originalTransactionId == id` があれば `FinanceError.refunded`。
3. `finance.payments` に `transactionId == id` があれば `FinanceError.linkedToPayment`（サブスクを含むすべての支払記録。取消は `revertRecordedPayment` を使う）。
4. `eventId == id` かつ `kind` が `.transaction` または `.refund` の記帳を削除。
5. 所有物の `purchaseTransactionId` / `saleTransactionId`、修理の `transactionId` が `id` なら `nil` にする。
6. 1 回の `commit` で行を削除し、`StoredFinanceState` 行が存在すればペイロードを書き戻す（行がなければ作らない）。
- `FinanceRules.validate` は呼ばない。`PlanOccurrence.transactionId`・`ImportedPayment.transactionId` は残す（消えた取引を指したままでよい。`BackupFormat.validate` は存在する場合だけ検査する）。

#### `revertRecordedPayment(id:to:)`

1. `StoredFinanceState` がちょうど 1 行でなければ `FinanceError.missing`。対象支払がなければ `FinanceError.changed`。
2. `FinanceRules.revertRefusal(of:to:in:)` が非 `nil` ならその `PaymentRevertRefusal` を投げる。契約がなければ `FinanceError.missing`。
3. `settlementEventId` がある場合（分割払い・ローン）: その `eventId` の `.loanSettlement` 記帳を全削除（1 件も消えなければ `FinanceError.missing`）、`principalAmount`・`interestAmount`・`settlementEventId` を `nil`。契約が分割計画（`totalPayment != nil`）で `status == .ended` なら `.active` に戻し `updatedAt = Date()`。
   `settlementEventId` も `transactionId` もなければ `FinanceError.invalid`。
4. `transactionId` がある場合: 取引行（2 行以上は `duplicateID`）と貯蓄フラグ行を削除対象にし、`eventId == transactionId` の `.transaction` 記帳を削除、所有物・修理のリンクを `nil`。
5. 支払を `status = to`、`actualAmount = nil`、`transactionId = nil`、`updatedAt = Date()`。
6. 残る取引で `FinanceRules.validate` → 1 回の `commit`。

### 3.5 読み取り

| メソッド | 振る舞い |
| --- | --- |
| `allTransactions()` | 全行 + 貯蓄フラグ結合。並び順は不定 |
| `transactions(in:categoryId:)` | `range.contains(occurredAt)`（開始含む・終了含まず）。並び: `occurredAt` 降順 → `createdAt` 降順 → `id.uuidString` 昇順 |
| `categories(type:)` | `(sortOrder, id.uuidString)` 昇順 |
| `find(id:)` / `budget(monthKey:)` | 2 件以上で `duplicateID` |
| `snapshot()` | 生の全データ（論理重複を含む）を `BackupSnapshot` で返す。`StoredFinanceState` 0 行は `FinanceState()` |
| `displaySnapshot()` | 論理重複を畳んだ表示用スナップショット（§3.6） |

### 3.6 論理重複（`displaySnapshot` / `hasLogicalDuplicates`）

CloudKit 同期では一意制約がないため、同じ論理 ID の行が複数端末から届きうる。表示は `displaySnapshot()` で畳む。

| コレクション | 論理キー | 勝者の基準 |
| --- | --- | --- |
| `transactions` | `id.uuidString` | `updatedAt` が新しい方 |
| `categories` | `id.uuidString` | 同上 |
| `budgets` | `monthKey` | 同上 |
| `categoryBudgets` | `categoryId.uuidString` | 同上 |
| `recurringPlans` | `id.uuidString` | 同上 |
| `occurrences` | `key`（`"<planId>:<年>-<月>-<日>"`、ゼロ埋めなし） | 同上 |
| `importedPayments`, `lifeCostSettings`, `finance` | 畳まない | — |

- `updatedAt` が等しいときは `JSONEncoder`（`outputFormatting = .sortedKeys`）で符号化したバイト列が辞書順で小さい方が勝つ。
- 結果配列は論理キー文字列の昇順。
- いずれかのコレクションの件数が減れば `hasLogicalDuplicates = true`。`KakeiboViewModel.refresh` が `duplicateWarning` に写し、設定画面が「同期による重複を検出しました。最新の値を表示しています。重複データの変更・復元は開発者による確認が必要です。」を表示する（`PersonalKakeibo/Presentation/SettingsView.swift`）。
- 書き込みは生の `snapshot()` を使う。論理重複があると `BackupFormat.validate`（ID 重複で `KakeiboError.duplicateID`、`monthKey` 重複で `StoreError.conflict`）が失敗し、`FinanceUseCases` 経由の書き込みと復元はすべて失敗する。重複行を自動で物理削除・統合する処理はない。

### 3.7 初期カテゴリ（`seed`）

`Store.seed()` は次の固定 ID のカテゴリのうち存在しないものだけを挿入する。ID 書式は `"00000000-0000-4000-8000-%012d"`（連番 1〜9）。`createdAt` / `updatedAt` は `Date(timeIntervalSince1970: 0)`。

| 連番 | 名前 | 区分 | `sortOrder` |
| --- | --- | --- | --- |
| 1 | 食費 | expense | 0 |
| 2 | 日用品 | expense | 1 |
| 3 | 交通費 | expense | 2 |
| 4 | 住居費 | expense | 3 |
| 5 | 医療費 | expense | 4 |
| 6 | 娯楽費 | expense | 5 |
| 7 | その他 | expense | 6 |
| 8 | 給与 | income | 0 |
| 9 | その他 | income | 1 |

アプリ起動時（`PersonalKakeibo/App/PersonalKakeiboApp.swift`（`PersonalKakeiboApp.start`））と共有ストアの新規準備時に呼ぶ。

### 3.8 変更通知

`Store.init` は `NSPersistentStoreRemoteChange` を購読し、受信時に MainActor で `didChange?()` を呼ぶ。`KakeiboViewModel` は `didChange` に `refresh()` を設定する。ローカルの書き込み後は呼び出し側が明示的に `refresh()` する。加えて `ContentView` は `scenePhase == .active` で `refresh()` する。

---

## 4 共有ストア（App Group）

定義: `PersonalKakeibo/Infrastructure/SharedStore.swift`（`SharedStore`, `SharedStoreReady`, `SharedStoreError`）

### 4.1 配置

| 項目 | 値 |
| --- | --- |
| App Group ID | Info.plist キー `KakeiboAppGroup`。未設定時 `group.com.example.PersonalKakeibo.shared`。ビルド設定 `KAKEIBO_APP_GROUP`（`project.yml`） |
| ルート | `containerURL(forSecurityApplicationGroupIdentifier:)/Kakeibo/`（なければ作成。コンテナ取得不可は `SharedStoreError.unavailable`） |
| `store.lock` | プロセス間ロックファイル（§4.2） |
| `shared.store` | SwiftData ストア本体（`KakeiboSchema`、`KakeiboMigrationPlan`） |
| `ready.json` | 準備完了マーカー。`SharedStoreReady { deviceID: UUID, cloudContainer: String? }` を既定 `JSONEncoder` で `.atomic` 書き込み |
| `widget-error.json` | Widget 操作の失敗メッセージ `{ sessionID, message }`（[08-widget-and-notifications.md](08-widget-and-notifications.md)） |
| 旧ストア | `ModelConfiguration(schema: Schema(versionedSchema: KakeiboSchemaV4.self), groupContainer: .none, cloudKitDatabase: .none).url`（SwiftData 既定のアプリ内 URL） |

アプリ本体と Widget 拡張は同じ App Group を entitlements `com.apple.security.application-groups` に持つ（`PersonalKakeibo/App/App.entitlements`, `PersonalKakeiboWidget/Widget.entitlements`）。`Infrastructure` は両ターゲットにコンパイルされる（`project.yml`）。

### 4.2 プロセス間ロック（`SharedStoreLock`）

定義: `PersonalKakeibo/Infrastructure/SharedStoreLock.swift`（`SharedStoreLock.withLock`）

- `url == nil` ならロックせず本体を実行する。
- `open(path, O_CREAT | O_RDWR, S_IRUSR | S_IWUSR)`（0600）。失敗は `StoreError.conflict`。
- `flock(LOCK_EX | LOCK_NB)` を 10 ms 間隔（`usleep(10_000)`）で再試行し、3 秒で打ち切る。`EWOULDBLOCK` 以外の失敗または期限切れは `StoreError.conflict`。
- 本体終了後に `LOCK_UN`、`close`。
- 同一プロセス内の再入は `Store.access` の `operationContext` 判定で回避する（ロックを二重に取らない）。

### 4.3 `SharedStore.open(root:legacyURL:isWidget:cloud:beforeReady:)`

全体を `store.lock` のロック内で実行する。

1. `ready.json` が存在する（準備済み）:
   - デコードする。`shared.store` がなければ `SharedStoreError.inconsistent`。
   - アプリ（`isWidget == false`）で、Info.plist の `KakeiboCloudContainer` と `ready.cloudContainer` が違えば `SharedStoreError.inconsistent`（CloudKit 設定は準備時の値で固定される）。
2. 存在しない（未準備）:
   - Widget なら `SharedStoreError.needsPreparation`（アプリを一度起動する必要がある）。
   - アプリなら `SharedStoreReady(deviceID: UUID(), cloudContainer: cloud)` を作る。
3. `ModelConfiguration(schema:url: shared.store, cloudKitDatabase: ready.cloudContainer.map { .private($0) } ?? .none)` で `ModelContainer` を開く（`KakeiboMigrationPlan`）。
4. 未準備のときだけ移行または初期化を行う（ロック付きでない `Store` で実行）:
   - 旧ストアファイルがある: 旧ストアを V4 スキーマ・`KakeiboLegacyMigrationPlan` で開き `snapshot()` を取る。共有ストアの現在値と `equivalent` でなければ、共有ストアが完全に空（`BackupSnapshot(transactions: [], categories: [], budgets: [])` と等しい）であることを要求し（違えば `inconsistent`）、`apply(original, expecting: current)` でコピーする。最後に再度 `equivalent` を確認する（違えば `inconsistent`）。旧ストアは削除しない。
   - 旧ストアがない: `seed()`。
   - `beforeReady()`（テスト用フック）→ `ready.json` を書く。マーカーはデータのコピーと検証が終わってから書くため、途中失敗時は Widget に公開されない。
5. `Store(container:lockURL: store.lock)` と `ready` を返す。

`SharedStoreError` のメッセージは [09-errors-and-messages.md](09-errors-and-messages.md)。

### 4.4 起動経路

`PersonalKakeiboApp.start()`（`PersonalKakeibo/App/PersonalKakeiboApp.swift`）:

- 起動引数 `-uiTestScenario <名前>` があれば §6 のメモリストア。
- なければ `SharedStore.open(isWidget: false)` → `store.seed()` → `KakeiboViewModel(store:…)`。
- 失敗時は「家計簿を開けません」とエラー文 +「既存データは削除していません。」、「再試行」ボタンを表示する。空ストアへの切り替えはしない。

---

## 5 CloudKit 構成

定義: `PersonalKakeibo/Infrastructure/SharedStore.swift`（`SharedStore.open`）, `PersonalKakeibo/Infrastructure/CloudAccount.swift`（`CloudAccount.description`）, `PersonalKakeibo/App/PersonalKakeiboApp.swift`（`AppDelegate`）

| 項目 | 内容 |
| --- | --- |
| 有効化条件 | Info.plist キー `KakeiboCloudContainer`（文字列）が存在すること。存在すれば `shared.store` を `.private(<container>)` で開き、`AppDelegate` が `registerForRemoteNotifications()` を呼ぶ |
| 本リポジトリの既定 | `project.yml` と `PersonalKakeibo/App/Info.plist` は `KakeiboCloudContainer` を設定しない。entitlements は App Group のみで iCloud/CloudKit 権限を持たない。よって既定ビルドは端末内保存のみで同期しない |
| 同期対象 | 有効時は `KakeiboSchema` の全エンティティ（`StoredWidgetEntry` を含む。`deviceID` で端末ごとに分かれる）。独自同期エンジンはない |
| 固定 | 有効／無効と container ID は `ready.json` の `cloudContainer` に固定され、後から変えるとアプリは `SharedStoreError.inconsistent` で起動しない |
| 状態表示 | 設定画面で `CloudAccount.description()` を表示する（下表） |

| 条件 | 表示文 |
| --- | --- |
| `KakeiboCloudContainer` なし | 端末内に保存します。iCloud同期はこのビルドで設定されていません。 |
| `.available` | iCloudにログインしています。同期完了は確認していません。 |
| `.noAccount` | iCloudにログインしていません。端末内の記録は利用できます。 |
| `.restricted` | iCloudの利用が制限されています。端末内の記録は利用できます。 |
| `.temporarilyUnavailable` | iCloudを一時的に利用できません。時間をおいて確認してください。 |
| `.couldNotDetermine` / 例外 | iCloudの状態を確認できません。通信や設定を確認してください。 |
| `@unknown default` | iCloudの状態を確認できません。 |

---

## 6 端末設定（`UserDefaults`）

定義: `PersonalKakeibo/Infrastructure/DevicePreferences.swift`（`DevicePreferences`）, `PersonalKakeibo/Infrastructure/SharedStore.swift`（`SharedStore.reloadWidgets`, `WidgetEntryRuntime.snapshot`）, `PersonalKakeibo/Infrastructure/UITestScenario.swift`

端末ローカルで同期もバックアップもしない。

| ドメイン | キー | 型・形式 | 既定 | 用途 |
| --- | --- | --- | --- | --- |
| `standard` | `defaultExpense` | UUID 文字列 | なし | 支出の初期ジャンル |
| `standard` | `defaultIncome` | UUID 文字列 | なし | 収入の初期ジャンル |
| `standard` | `hasCompletedWelcome` | Bool | `false` | 初回案内の完了 |
| `standard` | `lastContractCategory` | UUID 文字列 | なし | 最後に保存した契約のカテゴリ（クイック登録の初期値） |
| `standard` | `reminderSlots` | `[ReminderSlot]` の JSON（既定 `JSONEncoder`） | 07:00 / 12:00 / 18:00（id 0/1/2、すべて有効） | 通知時刻。読み込み時に 3 件かつ `ReminderSlot.validate` を満たさなければ既定に戻す |
| `standard` | `uiTestScenario` | 文字列（起動引数 `-uiTestScenario`） | なし | §7 |
| App Group スイート | `defaultExpense` | UUID 文字列 | なし | `reloadWidgets()` が `standard` の値を写す。Widget が初期ジャンルに使う |
| `com.example.PersonalKakeibo.uitest` | `hasCompletedWelcome` ほか | — | 起動ごとに全消去 | UI テスト用の隔離設定 |

- `setDefault` は値を保存し、`defaults === UserDefaults.standard` のときだけ `SharedStore.reloadWidgets()` を呼ぶ。
- `refresh()` は既定ジャンルが存在しない・区分違い・アーカイブ済みなら `nil` に戻す（`KakeiboViewModel.refresh`）。
- `setSlots` は 3 件かつ `ReminderSlot.validate` でなければ `StoreError.conflict`。

---

## 7 UI テスト用メモリストア（`UITestScenario`）

定義: `PersonalKakeibo/Infrastructure/UITestScenario.swift`（`UITestScenario`）。要件は [ui-test-automation](../../openspec/specs/ui-test-automation/spec.md)。

- `makeStore(named:now:)`: 未知の名前は `Failure.unknown(name)`。`ModelConfiguration(schema: KakeiboSchema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)`、`KakeiboMigrationPlan`、`lockURL` なし → `seed()` → 下表の投入。日付はすべて `now` 基準。
- `isolatedDefaults(launch:)`: スイート `com.example.PersonalKakeibo.uitest` を `removePersistentDomain` で空にし、起動時の `hasCompletedWelcome` だけを写す。取得不可は `Failure.defaultsUnavailable`。
- 共有ストア・端末の `UserDefaults.standard`・Widget 設定には触れない。

| シナリオ（rawValue） | 投入内容（すべてアプリの UseCase 経由） |
| --- | --- |
| `empty` | 初期カテゴリのみ |
| `accountsOnly` | 口座「シナリオ銀行」（bank、開始残高 300,000）、「シナリオカード」（creditCard、0）。開始日は `now` の 2 か月前 |
| `withContracts` | 上記 + 「シナリオ現金」（cash、0）、サブスク「シナリオ配信サービス」（1,490 円、毎月、初回=今日）、分割払い「シナリオ分割払い」（元本・総額 120,000、12 回、購入日=1 か月前、初回=今日、支払元=銀行、未払口座=カード）、`ensurePayments(through: 今日+3か月)`、当月予算 100,000 |
| `withRecordedPayments` | `accountsOnly` の 2 口座 + 同サブスク + 分割払い（総額 121,200）、`ensurePayments`。サブスク初回分を銀行から記録、分割初回分を `suggestedSplit` の元本で記録、支出 3,000「返金のある支出」に 1,000 を返金、支出 500「普通の支出」。すべて今日付・銀行口座 |

カテゴリは区分 expense の先頭（`categories(type: .expense).first`）を使う。

---

## 8 JSON バックアップ形式

定義: `PersonalKakeibo/Infrastructure/BackupFormat.swift`（`BackupFile`, `BackupFormat`）

### 8.1 トップレベル

`BackupFormat.encode` は常に `schemaVersion: 6` で、`outputFormatting = [.prettyPrinted, .sortedKeys]` で出力する。

| キー | 型 | 出力 | 読み込み時の必須性 |
| --- | --- | --- | --- |
| `schemaVersion` | 整数 | `6` | 必須。1〜6 以外は `StoreError.unsupported` |
| `exportedAt` | 日付文字列 | 出力時刻 | 必須（値は使わない） |
| `transactions` | `Transaction[]` | 常に | 必須 |
| `categories` | `Category[]` | 常に | 必須 |
| `budgets` | `Budget[]` | 常に | 必須 |
| `categoryBudgets` | `CategoryBudget[]` | 常に | 任意（欠落は空） |
| `recurringPlans` | `RecurringPlan[]` | 常に | 任意 |
| `occurrences` | `PlanOccurrence[]` | 常に | 任意 |
| `importedPayments` | `ImportedPayment[]` | 常に | v3 以上は必須、v1/v2 は欠落か空配列 |
| `lifeCostSettings` | `LifeCostSetting[]` | 常に | 同上 |
| `finance` | `FinanceState` | 常に | v4 以上は必須、v3 以下は欠落（`null` 可） |

`schemaVersion` と `exportedAt` は Swift の合成 `Decodable` で非 Optional のため、キー欠落は `DecodingError` になる。

### 8.2 各要素のフィールド

キー名はプロパティ名そのまま。Optional の `nil` は出力しない。

| 型（定義） | フィールド |
| --- | --- |
| `Transaction`（`Domain/Models.swift`） | `id`, `type`, `amount`, `categoryId`, `occurredAt`, `memo`, `source`, `createdAt`, `updatedAt`, `isSavingsEligible`（読み込み時は欠落で `false`） |
| `Category`（同） | `id`, `name`, `type`, `sortOrder`, `isArchived`, `createdAt`, `updatedAt` |
| `Budget`（同） | `id`, `monthKey`, `amount`, `createdAt`, `updatedAt` |
| `CategoryBudget`（`Domain/Planning.swift`） | `id`, `categoryId`, `dailyAmount?`, `monthlyAmount?`, `reminds`, `updatedAt` |
| `RecurringPlan`（同） | `id`, `type`, `categoryId`, `amount`, `memo`, `startDate`, `recurrence`（`daily`/`weekly`/`monthly`）, `isEnabled`, `reminds`, `updatedAt` |
| `PlanOccurrence`（同） | `id`, `planId`, `dueDate`, `status`（`recorded`/`skipped`）, `transactionId?`, `updatedAt` |
| `ImportedPayment`（`Domain/LifeCostPayments.swift`） | `id`, `sourceApp`（`"LifeCost"`）, `sourceDatasetId`, `source`（`PaymentRecord`）, `name`, `amount`, `dueDate`（日付文字列）, `categoryId`, `status`（`pending`/`recorded`/`dismissed`/`cancelled`）, `transactionId?`, `importedAt`, `updatedAt` |
| `PaymentRecord`（`LocalPackages/LifeCostIntegration/Sources/LifeCostIntegration/PaymentExport.swift`） | `sourceItemId`, `paymentOccurrenceId`, `revision`, `status`, `updatedAt`（文字列）, `name?`, `amount?`, `currency?`, `dueDate?`, `category?`, `paymentType?`, `syncEnabled?` |
| `LifeCostSetting`（`Domain/LifeCostPayments.swift`） | `id`, `datasetId`, `categoryMappings`（文字列→UUID）, `updatedAt` |
| `FinanceState`（`Domain/IntegratedFinance.swift`） | `accounts`, `postings`, `contracts`, `payments`, `assets`, `repairs`, `refunds`, `importedDatasetIds` |
| `FinanceAccount` | `id`, `name`, `kind`, `openingDate`, `openingBalance`, `isArchived`, `updatedAt` |
| `AccountPosting` | `id`, `accountId`, `eventId`, `kind`（`transaction`/`refund`/`transfer`/`cardSettlement`/`loanSettlement`/`installmentPurchase`/`installmentCancellation`）, `date`, `amount` |
| `FinanceContract` | `id`, `seriesId`, `name`, `kind`, `categoryId`, `expectedAmount`, `isVariable`, `interval`（`{count, unit}`）, `startDate`, `firstDueDate`, `endDate?`, `renewalDate?`, `cancellationDeadline?`, `autoRenew`, `automaticallyRecordPayment?`, `status`, `paymentAccountId?`, `liabilityAccountId?`, `necessity`, `usageFrequency`, `memo`, `insurance?`, `financedAssetId?`, `maximumCycles?`, `finalAmount?`, `principal?`, `generationStart?`, `legacySyncEnabled?`, `replacedRecurringPlanId?`, `legacyDatasetId?`, `totalPayment?`, `bonusMonths?`, `bonusAmount?`, `updatedAt` |
| `InsuranceDetails` | `company`, `productName`, `insuranceType`, `coverage`, `insuredAmount?`, `deductible?`, `maturityDate?`, `cancellationTerms`, `reviewDate?` |
| `ScheduledPayment` | `id`, `contractId`, `seriesId`, `cycleIndex`, `dueDate`, `coverageStart`, `expectedAmount`, `actualAmount?`, `principalAmount?`, `interestAmount?`, `status`, `transactionId?`, `settlementEventId?`, `isOverridden`, `legacyDatasetId?`, `legacySource?`（`PaymentRecord`）, `plannedPrincipal?`, `plannedInterest?`, `updatedAt` |
| `OwnedAsset` | `id`, `name`, `category`, `purchaseDate`, `purchasePrice`, `expectedResidual`, `usefulMonths`, `isUsed`, `releaseDate?`, `warrantyEnd?`, `supportEnd?`, `saleDate?`, `salePrice?`, `purchaseTransactionId?`, `saleTransactionId?`, `memo`, `legacyDatasetId?`, `legacyPurchaseMethod?`, `legacyPaid?`, `updatedAt` |
| `AssetRepair` | `id`, `assetId`, `date`, `amount`, `transactionId?`, `memo` |
| `FinanceRefund` | `id`, `originalTransactionId`, `date`, `amount`, `accountId?`, `memo` |

各値の意味と不変条件は [03-domain-model.md](03-domain-model.md)。`UUID` は大文字文字列、enum は `rawValue`、金額は JSON 整数。

### 8.3 日付の符号化

`Date` 型のフィールドはすべて同じ形式（`BackupFormat.dateString` / `parseDate`、`LockedBackupDates`）。

- 出力: `YYYY-MM-DDTHH:MM:SS.nnnnnnnnnZ`（UTC、小数秒は常に 9 桁）。
  - `reference = timeIntervalSinceReferenceDate` の整数部（`floor`）を `ISO8601DateFormatter`（`[.withInternetDateTime]`）で整形し、末尾の `Z` を除いて `.%09lldZ` を付ける。
  - ナノ秒 = `min(999_999_999, round((reference - floor(reference)) × 1e9))`。
- 入力: 末尾 `Z` 必須、最後の `.` 以降 `Z` までが 1〜9 桁の数字のみ。`.` より前 + `Z` を `ISO8601DateFormatter`（`[.withInternetDateTime]`）で解析し、小数部を秒に加える。オフセット表記（`+09:00`）、小数秒なしは拒否（`StoreError.invalidData`）。
- 文字列で持つ日付（`ImportedPayment.dueDate`、`PaymentRecord.updatedAt` など）はこの規則の対象外で、LifeCost 側の `PaymentDates` の形式に従う。

### 8.4 読み込み（`BackupFormat.decode`）の検査順

1. サイズ > 50 × 1024 × 1024 バイト → `StoreError.invalidData`。
2. `IntegerJSON.validate`: JSON として妥当で、文字列外の数値トークンに `.`・`e`・`E` を含まないこと（違反は `IntegrationError.invalid`）。定義 `LocalPackages/LifeCostIntegration/Sources/LifeCostIntegration/PaymentExportCodec.swift`（`IntegerJSON`）。
3. トップレベルがオブジェクトでなければ `StoreError.invalidData`。
4. 金額の型検査: `transactions[].amount`、`budgets[].amount`、`recurringPlans[].amount`、`categoryBudgets[].dailyAmount` / `monthlyAmount`（後者 2 つは欠落・`null` 可）が `NSNumber` でかつ `objCType` が `d` / `f` / `c`（浮動小数・真偽値）でないこと。違反は `KakeiboError.invalidAmount`。`transactions` と `budgets` が配列でなければ `StoreError.invalidData`（`recurringPlans` / `categoryBudgets` は欠落可）。
5. `JSONDecoder` で `BackupFile` をデコード（日付は §8.3）。
6. バージョン別の必須・禁止（§8.5）。
7. `BackupFormat.validate(file.snapshot)`（§8.6）。

### 8.5 `schemaVersion` ごとの差

| 版 | 追加・要件 | 根拠 |
| --- | --- | --- |
| 1 | 取引・カテゴリ・月予算の 3 配列。計画系 3 配列は欠落可。`importedPayments` / `lifeCostSettings` は欠落または空、`finance` は欠落 | `BackupFormat.decode` |
| 2 | デコード上は v1 と同一扱い（計画系 3 配列はどの版でも任意） | 同上 |
| 3 | `importedPayments`・`lifeCostSettings` が必須（空配列可）。`finance` は欠落必須 | 同上 |
| 4 | `finance` が必須。分割計画データ（`usesInstallmentPlans`）を含めば `StoreError.invalidData` | 同上 |
| 5 | 分割計画データを許可。ボーナスデータ（`usesBonusPlans`）を含めば `StoreError.invalidData` | 同上 |
| 6（現行） | ボーナスデータを許可 | 同上 |

- `FinanceState.usesInstallmentPlans` = いずれかの契約に `totalPayment`、いずれかの支払に `plannedPrincipal` か `plannedInterest`、または `installmentPurchase` / `installmentCancellation` の記帳がある（`PersonalKakeibo/Domain/IntegratedFinance.swift`）。
- `FinanceState.usesBonusPlans` = いずれかの契約に `bonusMonths` か `bonusAmount` がある。
- 違反のエラーはすべて `StoreError.invalidData`。範囲外の版は `StoreError.unsupported`。

### 8.6 スナップショット検証（`BackupFormat.validate`）

出力・読み込み・プレビュー・適用のすべてで呼ぶ。

| # | 規則 | エラー |
| --- | --- | --- |
| 1 | `transactions`・`categories`・`budgets`・`categoryBudgets`・`recurringPlans`・`occurrences`・`importedPayments`・`lifeCostSettings` の ID を合わせて重複なし（種別をまたいでも不可。`finance` 内の ID は対象外） | `KakeiboError.duplicateID` |
| 2 | `budgets` の `monthKey` 重複なし | `StoreError.conflict` |
| 3 | カテゴリ名: 前後空白除去後に空でない、40 文字以内 | `KakeiboError.invalidCategoryName` |
| 4 | 取引: `memo` 1,000 文字以内 | `StoreError.invalidData` |
| 5 | 取引: `AmountValidator.validate(entry, category:, previous: entry)`（金額 > 0、カテゴリ存在、区分一致。アーカイブ済みカテゴリは自身を前値として許容） | `KakeiboError.invalidAmount` / `missingCategory` / `categoryTypeMismatch` |
| 6 | 月予算: `Month(key:)` 妥当、`amount > 0` | `invalidMonth` / `invalidAmount` |
| 7 | `categoryBudgets` の `categoryId` 重複なし、`occurrences` の `key` 重複なし | `StoreError.conflict` |
| 8 | 日額・月額予算: カテゴリが expense、各額は `nil` か > 0 | `missingCategory` / `invalidAmount` |
| 9 | 繰り返し計画: `memo` 1,000 文字以内、`startDate` が 0001-01-01〜9999-12-31（`Planning.isSupportedDate`）、金額・カテゴリ検証 | `StoreError.invalidData` / 5 と同じ |
| 10 | `LifeCostValidation.validate`（設定 1 件以下、`key` 重複なし、記録済みは `transactionId` 必須 ほか） | `IntegrationError.*` |
| 11 | `FinanceRules.validate(finance, categories:, transactions:)`（件数上限・参照整合・分割計画の整合。詳細 [04-business-rules.md](04-business-rules.md)） | `FinanceError.*` |
| 12 | 発生記録: `planId` が存在、`dueDate` が対応範囲内で東京時間の 0 時、`status == .recorded` ⇔ `transactionId != nil`。`transactionId` の取引が存在すればその `source == .recurring`（存在しない場合は許容） | `StoreError.invalidData` |

`BackupFormat.equivalent(a, b)`: 各コレクションを `id.uuidString` で並べ替えて比較し、`finance` は `==`（配列順を含む）で比較する。

### 8.7 出力（`BackupFormat.encode`）

`validate` を通してから符号化する（不正なデータは出力しない）。`KakeiboViewModel.exportData(csv:)` は `store.snapshot()`（生データ）を取り、符号化を `Task.detached` で実行する。既定ファイル名は `kakeibo-backup`（JSON）、`kakeibo-transactions`（CSV）（`SettingsView`）。

---

## 9 CSV 出力

定義: `PersonalKakeibo/Infrastructure/BackupFormat.swift`（`BackupFormat.csv`）。閲覧用で、復元には使わない。

- 事前に `validate(snapshot)`。
- ヘッダ: `id,type,amount,categoryId,categoryName,occurredAt,memo,source,createdAt,updatedAt,isSavingsEligible`
- 行: `transactions` を `occurredAt` 昇順。返金・口座・契約は出力しない。
- 改行 `\r\n`、末尾にも `\r\n`。UTF-8（BOM なし）。

| 列 | 値 | 引用 |
| --- | --- | --- |
| `id` | `uuidString` | `"…"` |
| `type` | `income` / `expense` | `"…"` |
| `amount` | 10 進整数 | なし |
| `categoryId` | `uuidString` | `"…"` |
| `categoryName` | カテゴリ名 | `"…"`、式対策あり |
| `occurredAt` | `ISO8601DateFormatter`（`[.withInternetDateTime, .withFractionalSeconds]`、UTC、ミリ秒 3 桁） | `"…"` |
| `memo` | メモ | `"…"`、式対策あり |
| `source` | `manual` / `receipt` / `recurring` / `lifecost` | `"…"` |
| `createdAt` / `updatedAt` | `occurredAt` と同形式 | `"…"` |
| `isSavingsEligible` | `true` / `false` | なし |

- 引用: 値中の `"` を `""` に置き換え、全体を `"` で囲む。
- 式対策: `categoryName` と `memo` は、前後空白を除いた先頭文字が `=`・`+`・`-`・`@` のいずれかなら、元の値の先頭に `'` を付ける。保存データは変えない。

---

## 10 復元（プレビューと適用）

定義: `PersonalKakeibo/Presentation/KakeiboViewModel.swift`（`previewImport`, `restore`）, `PersonalKakeibo/Infrastructure/BackupFormat.swift`（`BackupFormat.preview`, `ImportPreview`）, `PersonalKakeibo/Presentation/SettingsView.swift`

### 10.1 流れ

1. 設定画面のトグル「同じIDの内容を上書きする」（`overwrite`、既定 `false`）を選ぶ。トグルを変えるとプレビューは破棄される。
2. 「JSONを選んで復元プレビュー」→ `.fileImporter`（`.json` のみ）。
3. `previewImport(url, overwrite:)`: `Task.detached` でセキュリティスコープを開き、`fileSize` が取得でき 50 MiB 以下であることを確認（違反・取得不可は `StoreError.invalidData`）→ `BackupFormat.decode`。MainActor で `BackupFormat.preview(incoming, current: store.snapshot(), overwrite:)`。
4. 画面に「追加 N件・更新 M件」を表示。「確認して復元」で `restore(preview)`、「復元をキャンセル」で破棄（書き込みなし）。
5. `restore` = `store.apply(preview.merged, expecting: preview.original)`。成功時は `refresh()` とメッセージ「復元しました（端末保存）」。

### 10.2 マージ規則（`BackupFormat.preview`）

1. `validate(incoming)`、`validate(current)`。ファイル内の参照は既存データで補わない（ファイル単体で整合していること）。
2. 同じ ID のカテゴリで `type` が違えば `KakeiboError.categoryTypeMismatch`。
3. 各コレクションを ID で突き合わせる（`merge`）。対象: トップレベル 8 配列と `finance` の `accounts`・`postings`・`contracts`・`payments`・`assets`・`repairs`・`refunds`。

| 取り込み側の要素 | 既存に同 ID なし | 既存に同 ID・同内容 | 既存に同 ID・異なる内容 |
| --- | --- | --- | --- |
| `overwrite == false`（追加） | 末尾に追加、`additions += 1` | 変更なし | `StoreError.conflict`（プレビュー全体が失敗） |
| `overwrite == true`（上書き） | 末尾に追加、`additions += 1` | 変更なし | 取り込み側で置換、`updates += 1` |

   - バックアップにない既存データはどちらの方式でも残る（削除しない）。
   - `importedDatasetIds` は和集合を `uuidString` 昇順にする。
   - 件数は `finance` 内の要素も合算する。
4. `validate(merged)`（例: 別 ID・同 `monthKey` の月予算は `StoreError.conflict`）。
5. `LifeCostValidation.protectRestore(current:next:)`: 既存の各 `ImportedPayment` について、同じ `key` の要素が同じ `id`・`source.sourceItemId` で存在し、`pending` 以外から `pending` へ戻らず、`recorded` は `recorded` のまま同じ `transactionId` であること。違反は `IntegrationError.changed`。
6. `ImportPreview(original: current, merged:, additions:, updates:)` を返す。

### 10.3 適用時の再検査

`Store.apply`（§3.3）がプレビュー時点の `original` と現在の生スナップショットを比較し、違えば `StoreError.changed`（「プレビュー後にデータが変わりました。再度プレビューしてください。」）。部分集合検査と記録済み LifeCost 支払の保護も再度行う。失敗時はロールバックし、適用前の状態を保つ。

---

## 11 互換性・移行の対応表

| 時期（推定順） | SwiftData スキーマ | 追加された保存先 | バックアップ `schemaVersion` | 読み込み互換 |
| --- | --- | --- | --- | --- |
| 初版 | V1 1.0.0 | `StoredTransaction`, `StoredCategory`, `StoredBudget` | 1 | 現行で読める |
| 計画機能 | V2 2.0.0 | `StoredPlanningRecord`（日額・月額予算、繰り返し計画、発生記録） | 2（デコード上 v1 と同じ） | 読める |
| LifeCost 連携・貯蓄フラグ | V3 3.0.0 | `StoredLifeCostPayment`, `StoredLifeCostSetting`, `StoredSavingsFlag` | 3 | 読める |
| 統合家計 | V4 4.0.0 | `StoredFinanceState` | 4 | 読める（分割・ボーナスなし） |
| 分割払い | 変更なし（ペイロード内 Optional 追加） | `FinanceContract.totalPayment`、`ScheduledPayment.plannedPrincipal` / `plannedInterest`、記帳種別 `installmentPurchase` / `installmentCancellation` | 5 | 読める（ボーナスなし） |
| ボーナス払い | 変更なし（ペイロード内 Optional 追加） | `FinanceContract.bonusMonths` / `bonusAmount` | 6 | 現行の出力形式 |
| App Group 共有・Widget | 5.0.0（`KakeiboSchema`） | `StoredWidgetEntry`、保存先を App Group へ移動（旧ストアは V4 で読み、内容をコピー） | 変更なし | — |

- 現行アプリは常に v6 で出力する。v6 ファイルは古いアプリでは読めない（古い実装は 6 を `unsupported` とする）[INFERENCE: 旧版コードは本リポジトリに残っていないため、旧版の上限値は確認していない]。
- 分割払い・ボーナス払いは `git log` の `559f832 feat: raise the backup format to v5 for installment plans`、`1b5fb42 feat: add the bonus fields to plan contracts and raise the backup to v6` に対応する。

---

## 12 開発仕様書との差分

[docs/development-specification.md](../development-specification.md) の §7〜§8 に対し、コードは次のように変わっている。

| 仕様書の記述 | 現行コード |
| --- | --- |
| JSON のトップレベルは `schemaVersion`・`exportedAt`・`transactions`・`categories`・`budgets`、初版 `schemaVersion` 1 | 11 キー、出力は常に v6、読み込みは v1〜v6（§8） |
| ModelConfiguration で CloudKit Private Database を使う | `KakeiboCloudContainer` がある場合だけ使う。既定ビルドは未設定で同期しない（§5） |
| 復元プレビューで追加・更新・競合の件数を示す | 追加・更新件数だけを示す。競合（追加方式で内容違い）はプレビュー自体を `StoreError.conflict` で止める |
| ファイルサイズ上限は実測して決める | 50 MiB（`50 * 1024 * 1024` バイト）で固定 |
| 同じ ID を異なるモデル種別に使うファイルを拒否 | トップレベル 8 配列の間だけ検査する。`finance` 内の ID は種別内の重複だけを検査（`FinanceRules.validate`） |
| 保存は端末内の単一ストア | App Group の `shared.store` を Widget と共有し、ファイルロックで直列化する（§4） |

---

## 未確定・コードから読めない事項

- バックアップ v1 と v2 の歴史的な違い。現行の `BackupFormat.decode` は両者を区別しない。テストのコメント（`Tests/PersistenceTests/PlanningPersistenceTests.swift`「v1 has only the original three arrays.」）から、v2 で計画系 3 配列が加わったと推定するが、コード上の根拠はない。
- 旧ストア（App Group 移行前）の実ファイルパス。コードは SwiftData 既定 URL（`ModelConfiguration(...).url`）を参照するだけで、具体パスは OS 依存。
- CloudKit 有効時の実際の container ID、iCloud entitlements、Remote notifications の設定値。リポジトリには存在しない。
- CloudKit 有効時に `StoredFinanceState`（固定 ID の 1 行）が複数端末で別々に作られた場合の統合方法。コードは 2 行以上を `duplicateID` / `conflict` として扱うだけで、統合処理はない。初期カテゴリ（固定 ID）の端末間重複も同様に表示上の統合だけで、書き込みは失敗する。
- CSV で `occurredAt` が同じ取引どうしの順序（`sorted(by:)` の安定性に依存し、仕様として定めていない）。
- `DecodingError`（キー欠落・型不一致）の利用者向け文言。システムの `localizedDescription` がそのまま表示され、アプリ独自の文言はない。

## 関連

- [README.md](README.md)
- [01-system-overview.md](01-system-overview.md)
- [02-architecture.md](02-architecture.md)
- [03-domain-model.md](03-domain-model.md)
- [04-business-rules.md](04-business-rules.md)
- [06-use-cases.md](06-use-cases.md)
- [07-screens-and-navigation.md](07-screens-and-navigation.md)
- [08-widget-and-notifications.md](08-widget-and-notifications.md)
- [09-errors-and-messages.md](09-errors-and-messages.md)
- [10-build-test-ci-release.md](10-build-test-ci-release.md)
- [11-traceability.md](11-traceability.md)
