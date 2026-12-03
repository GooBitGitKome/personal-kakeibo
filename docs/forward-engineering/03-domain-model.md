# 03 ドメインモデル

この文書の範囲: `PersonalKakeibo/Domain/` に定義された全ての型（構造体・列挙型・値オブジェクト・リポジトリ境界）と、ドメインが利用する `LocalPackages/LifeCostIntegration` の型を、保存されるプロパティ・型・省略可否・`init` の既定値・意味・不変条件の単位で定義する。
計算規則・検査の手順は [04-business-rules.md](04-business-rules.md)、保存形式（SwiftData・バックアップ JSON）は [05-persistence-and-backup.md](05-persistence-and-backup.md) に置く。ここでは「何を持つか」を扱い、「どう計算するか」は扱わない。

## 1. 共通の前提

| 項目 | 内容 | 定義箇所 |
| --- | --- | --- |
| 金額 | 全て `Int64` の円（整数）。`Float`・`Double` で保存しない。表示用の割合だけ `Double` を使う | `PersonalKakeibo/Domain/Calculations.swift`（`AmountValidator`） |
| 換算額 | 月額換算は `Decimal`（端数を保持） | `PersonalKakeibo/Domain/IntegratedFinance.swift`（`BillingInterval.monthlyEquivalent`） |
| ID | `UUID`。`init` の既定値は `UUID()` | 各型の `init` |
| 日時 | `Foundation.Date`（絶対時刻）。日付の意味を持つ項目でも型は `Date` | 各型 |
| 暦 | グレゴリオ暦・`Asia/Tokyo` 固定。端末のタイムゾーンに依存しない | `PersonalKakeibo/Domain/Month.swift`（`Month.calendar`） |
| 日付の正規化 | `init` で東京の 0:00 に丸めるのは `FinanceAccount.openingDate` と `PlanOccurrence.dueDate` だけ。他の型は呼び出し側が丸める | `IntegratedFinance.swift`（`FinanceAccount.init`）、`Planning.swift`（`PlanOccurrence.init`） |
| 対応日付範囲 | 東京の 0001-01-01 0:00 以上、10000-01-01 0:00 未満 | `PersonalKakeibo/Domain/Planning.swift`（`Planning.isSupportedDate`） |
| 同値性 | 全ての値型は合成された `Equatable`（全プロパティ比較） | 各型 |
| 並行性 | 値型は全て `Sendable`。リポジトリ protocol は `@MainActor` | `PersonalKakeibo/Domain/Repositories.swift` |

モジュール構成: SwiftPM ターゲット `PersonalKakeiboDomain`（パス `PersonalKakeibo/Domain`）は `LifeCostIntegration` だけに依存する（`Package.swift`）。`LocalPackages/LifeCostCore`（`LifeCostDomain`）は `project.yml` から参照されておらず、アプリ・ドメインは使わない。

## 2. 年月 `Month`

定義: `PersonalKakeibo/Domain/Month.swift`（`Month`）。`Equatable`・`Sendable`。`Codable` ではない（保存時は `key` 文字列を使う）。

| メンバー | 型 | 意味 |
| --- | --- | --- |
| `static calendar` | `Calendar` | `Calendar(identifier: .gregorian)` に `TimeZone(identifier: "Asia/Tokyo")` を設定したもの。アクセスごとに新規生成する |
| `start` | `Date`（保存プロパティ） | 東京における月初 0:00 の絶対時刻（UTC では前日 15:00） |
| `end` | `Date`（計算） | `start` に 1 か月を足した翌月初 |
| `range` | `Range<Date>` | `start..<end`（月初を含み翌月初を含まない） |
| `key` | `String` | `String(format: "%04d-%02d", year, month)`。例 `2026-04` |
| `init(date: Date = Date())` | — | `date` を含む東京の月 |
| `init(key: String) throws` | — | 厳格な解析。失敗時 `KakeiboError.invalidMonth` |
| `shifted(_ count: Int)` | `Month` | `count` か月後（負で前） |

`init(key:)` が受理する条件（全て満たす）:

| 条件 | 例（不受理） |
| --- | --- |
| `-` で分割して 2 要素（空要素も数える） | `2026-04-01` |
| 文字数がちょうど 7 | `2026-4` |
| 年が `Int` に変換でき 1...9999 | `0000-01` |
| 月が `Int` に変換でき 1...12 | `2026-13` |
| `"%04d-%02d"` で再整形した文字列と完全一致 | `+202-01` |
| 暦で日付を生成できる | — |

`Month` 同士の比較は `start` の一致。`Month(date:)` は日付から月を求め、時刻は捨てる。

## 3. 収支（MVP 由来の型）

定義: `PersonalKakeibo/Domain/Models.swift`。`docs/development-specification.md` の「3 データモデル」から次の点がコードで変わっている: `TransactionSource` に `recurring`・`lifecost` が追加、`Transaction.isSavingsEligible` が追加、カテゴリ名は前後の空白を除いて判定する（[開発仕様書](../development-specification.md)）。

### 3.1 列挙型

| 型 | ケース（raw value = ケース名の文字列） | 意味 |
| --- | --- | --- |
| `TransactionType` | `income`, `expense` | 収入・支出 |
| `TransactionSource` | `manual`, `receipt`, `recurring`, `lifecost` | 取引の作成元。`manual`: 手入力（既定値）。`receipt`: 予約値で、現行コードに生成箇所はない。`recurring`: 繰り返し収支の記録（`PersonalKakeibo/Application/PlanningUseCases.swift`（`record`））。`lifecost`: 契約の支払記録・繰上返済手数料から作る取引（`PersonalKakeibo/Application/FinanceUseCases.swift`（`recordPayment`））。名前は旧 LifeCost 連携の名残 |

### 3.2 `Transaction`

`Identifiable, Codable, Equatable, Sendable`。

| プロパティ | 型 | 可変 | `init` 既定値 | 意味・不変条件 |
| --- | --- | --- | --- | --- |
| `id` | `UUID` | `let` | `UUID()` | 論理 ID。作成後不変 |
| `type` | `TransactionType` | `var` | 必須 | カテゴリの `type` と一致 |
| `amount` | `Int64` | `var` | 必須 | 1 以上 |
| `categoryId` | `UUID` | `var` | 必須 | 存在する `Category.id` |
| `occurredAt` | `Date` | `var` | 必須 | 取引日時。集計月は東京基準の `Month(date:)` |
| `memo` | `String` | `var` | `""` | 1,000 文字以内（検査はユースケース・バックアップ側） |
| `source` | `TransactionSource` | `var` | `.manual` | 作成元 |
| `isSavingsEligible` | `Bool` | `var` | `false` | 「節約可能」フラグ。JSON に無い場合は `false` として復号する（独自 `init(from:)`） |
| `createdAt` | `Date` | `let` | `Date()` | 作成日時。更新時も保持 |
| `updatedAt` | `Date` | `var` | `Date()` | 更新日時 |

`CodingKeys` は上記 10 項目。`isSavingsEligible` 以外は復号時に必須。

### 3.3 `Category`

| プロパティ | 型 | 可変 | 既定値 | 意味・不変条件 |
| --- | --- | --- | --- | --- |
| `id` | `UUID` | `let` | `UUID()` | 論理 ID |
| `name` | `String` | `var` | 必須 | 前後の空白・改行を除いて 1〜40 文字（`PersonalKakeibo/Application/SettingsUseCases.swift`（`validatedName`）、`PersonalKakeibo/Infrastructure/BackupFormat.swift`（`validate`）） |
| `type` | `TransactionType` | `let` | 必須 | 作成後変更不可 |
| `sortOrder` | `Int` | `var` | `0` | 表示順（昇順）。新規追加は同区分の最大値 + 1 |
| `isArchived` | `Bool` | `var` | `false` | `true` は新規入力の選択肢から除外。既存参照は維持 |
| `createdAt` | `Date` | `let` | `Date()` | |
| `updatedAt` | `Date` | `var` | `Date()` | |

### 3.4 `Budget`（月間予算）

| プロパティ | 型 | 可変 | 既定値 | 意味・不変条件 |
| --- | --- | --- | --- | --- |
| `id` | `UUID` | `let` | `UUID()` | |
| `monthKey` | `String` | `var` | 必須 | `Month.key` 形式。`Month(key:)` で解析できること。全体で一意（`BackupFormat.validate` は重複を `StoreError.conflict`） |
| `amount` | `Int64` | `var` | 必須 | 1 以上。未設定は `Budget` が存在しないことで表す |
| `createdAt` / `updatedAt` | `Date` | `let` / `var` | `Date()` | |

### 3.5 `KakeiboError`

定義: `Models.swift`（`KakeiboError`）。`Error, Equatable, LocalizedError`。

| ケース | `errorDescription` |
| --- | --- |
| `invalidAmount` | `金額は1以上の整数で入力してください。` |
| `missingCategory` | `カテゴリが見つかりません。選び直してください。` |
| `categoryTypeMismatch` | `収支区分に合うカテゴリを選んでください。` |
| `archivedCategory` | `アーカイブ済みのカテゴリは新規入力に使えません。` |
| `invalidCategoryName` | `カテゴリ名は1〜40文字で入力してください。` |
| `invalidMemo` | `メモは1,000文字以内で入力してください。` |
| `overflow` | `金額の合計が計算できる範囲を超えています。` |
| `notFound` | `対象のデータが見つかりません。再読み込みしてください。` |
| `duplicateID` | `同じIDのデータが複数あります。` |
| `invalidMonth` | `正しい年月を指定してください。` |

どの操作がどのエラーを投げるかは [09-errors-and-messages.md](09-errors-and-messages.md)。

### 3.6 `MonthlySummary`（計算結果）

定義: `Calculations.swift`（`MonthlySummary`）。保存しない。

| プロパティ | 型 | 意味 |
| --- | --- | --- |
| `income` | `Int64` | 範囲内の収入合計 |
| `expense` | `Int64` | 範囲内の支出合計 − 範囲内の返金合計（負になりうる） |
| `balance` | `Int64` | `income - expense` |
| `expensesByCategory` | `[UUID: Int64]` | 支出カテゴリ別の合計（返金を差し引く） |

算出規則は [04-business-rules.md](04-business-rules.md) の「月間集計」。

## 4. 予算・繰り返し収支

定義: `PersonalKakeibo/Domain/Planning.swift`。

### 4.1 `CategoryBudget`（カテゴリ別予算）

全プロパティ `var`。

| プロパティ | 型 | 既定値 | 意味・不変条件 |
| --- | --- | --- | --- |
| `id` | `UUID` | `UUID()` | |
| `categoryId` | `UUID` | 必須 | 支出カテゴリ。1 カテゴリに最大 1 件（`BackupFormat.validate`） |
| `dailyAmount` | `Int64?` | `nil` | 日額予算。設定時 1 以上 |
| `monthlyAmount` | `Int64?` | `nil` | 月額予算。設定時 1 以上 |
| `reminds` | `Bool` | `false` | 予算の通知対象。どちらの額も無いときは保存時に `false` へ落とす（`PlanningUseCases.setBudget`） |
| `updatedAt` | `Date` | `Date()` | |

### 4.2 `Recurrence`

| ケース（raw） | `label` |
| --- | --- |
| `daily` | `毎日` |
| `weekly` | `毎週` |
| `monthly` | `毎月` |

### 4.3 `RecurringPlan`（繰り返し収支）

全プロパティ `var`。

| プロパティ | 型 | 既定値 | 意味・不変条件 |
| --- | --- | --- | --- |
| `id` | `UUID` | `UUID()` | |
| `type` | `TransactionType` | 必須 | |
| `categoryId` | `UUID` | 必須 | `type` と同区分。無効化済みの計画だけアーカイブ済みカテゴリを保持できる |
| `amount` | `Int64` | 必須 | 1 以上 |
| `memo` | `String` | `""` | 1,000 文字以内 |
| `startDate` | `Date` | `Date()` | 発生日の起点。`Planning.isSupportedDate` を満たす。月次の基準日はこの日付の「日」 |
| `recurrence` | `Recurrence` | `.monthly` | |
| `isEnabled` | `Bool` | `true` | `false` は未処理一覧から除外 |
| `reminds` | `Bool` | `false` | 通知対象 |
| `updatedAt` | `Date` | `Date()` | |

メソッド `date(at index: Int) -> Date?` は第 `index` 回（0 始まり）の発生日を返す（[04](04-business-rules.md)）。

### 4.4 `OccurrenceStatus`・`PlanOccurrence`・`DuePlan`

| `OccurrenceStatus`（raw） | 意味 |
| --- | --- |
| `recorded` | 取引として記録済み |
| `skipped` | 記録せずに処理済み |

`PlanOccurrence`（処理済みの発生日。全プロパティ `var`）:

| プロパティ | 型 | 既定値 | 意味・不変条件 |
| --- | --- | --- | --- |
| `id` | `UUID` | `UUID()` | |
| `planId` | `UUID` | 必須 | 存在する `RecurringPlan.id` |
| `dueDate` | `Date` | 必須 | `init` で東京の 0:00 に丸める。保存値も 0:00 であること |
| `status` | `OccurrenceStatus` | 必須 | |
| `transactionId` | `UUID?` | `nil` | `status == .recorded` ⇔ 非 nil。参照先が残っていれば `source == .recurring`。取引削除後も処理済みのまま残す |
| `updatedAt` | `Date` | `Date()` | |
| `key`（計算） | `String` | — | `"\(planId.uuidString):\(year)-\(month)-\(day)"`（東京暦。月日は 0 埋めしない。例 `…:2026-4-5`）。全体で一意 |

`DuePlan`（未処理の発生。保存しない）: `plan: RecurringPlan`、`date: Date`、`id = PlanOccurrence.key(planId: plan.id, date: date)`。

### 4.5 `Planning`（名前空間）・`PlanningRepository`

`Planning` は静的関数だけを持つ（`isSupportedDate`・`pending`・`dailyEstimate`・`remaining`）。規則は [04](04-business-rules.md)。

`PlanningRepository`（`@MainActor`）: `save(_ budget: CategoryBudget)`、`save(_ plan: RecurringPlan)`、`deletePlan(id:)`（計画と発生記録を削除し、記録済み取引は残す）、`resolve(_ occurrence:transaction:)`（取引と発生記録を一括保存、または取引なしでスキップ）。

## 5. 統合家計（口座・契約・支払予定・所有物）

定義: `PersonalKakeibo/Domain/IntegratedFinance.swift`。

### 5.1 `FinanceError`

| ケース | `errorDescription` |
| --- | --- |
| `invalid` | `金額、日付、または関連するデータを確認してください。` |
| `duplicate` | `同じデータが既に登録されています。` |
| `missing` | `関連するデータが見つかりません。` |
| `changed` | `データが変更されました。再読み込みしてください。` |
| `overflow` | `金額が計算できる範囲を超えています。` |
| `linkedToPayment` | `この取引は、分割払い・ローンの支払いの記録です。管理の「支払予定」から変更してください。` |
| `refunded` | `返金の記録があるため、変更・削除できません。` |

### 5.2 `AccountKind`・`FinanceAccount`

| `AccountKind`（raw） | `label` | `isLiability` |
| --- | --- | --- |
| `cash` | `現金` | false |
| `bank` | `銀行口座` | false |
| `creditCard` | `クレジットカード` | true |
| `loan` | `借入金` | true |

`FinanceAccount`（全プロパティ `var`）:

| プロパティ | 型 | 既定値 | 意味・不変条件 |
| --- | --- | --- | --- |
| `id` | `UUID` | `UUID()` | |
| `name` | `String` | 必須 | 空白だけ不可、100 文字以内 |
| `kind` | `AccountKind` | 必須 | |
| `openingDate` | `Date` | 必須 | `init` で東京の 0:00 に丸める。対応日付範囲内 |
| `openingBalance` | `Int64` | 必須 | 0 以上。資産口座は残高、負債口座は未払残高を、どちらも正の数で持つ |
| `isArchived` | `Bool` | `false` | アーカイブ済み口座は新しい記帳先に使えない（ユースケース側の検査） |
| `updatedAt` | `Date` | `Date()` | |

### 5.3 `PostingKind`・`AccountPosting`（口座の仕訳）

`AccountPosting`（全プロパティ `var`）: `id: UUID = UUID()`、`accountId: UUID`、`eventId: UUID`、`kind: PostingKind`、`date: Date`、`amount: Int64`。`amount` の正は「資産口座の残高増」または「負債口座の未払残高増」。0 は不可。

`eventId` の参照先は `kind` で決まる:

| `PostingKind`（raw） | `eventId` の参照先 | 典型的な符号 | 作成元 |
| --- | --- | --- | --- |
| `transaction` | `Transaction.id`（存在必須） | 支出: 現金・銀行は負、カードは正。収入: 資産口座は正、負債口座は負。`loan` 口座への支出記帳は不可 | `FinanceUseCases.recordManual`・`recordPayment`（`postingAmount`） |
| `refund` | `FinanceRefund.id`（存在必須） | 資産口座は正、負債口座は負 | `FinanceUseCases.refund` |
| `transfer` | 振替ごとに生成した UUID（2 行で共有） | 出金元が負、入金先が正（両方とも資産口座） | `FinanceUseCases.transfer` |
| `cardSettlement` | 精算ごとに生成した UUID（2 行で共有） | 銀行が負、カードが負 | `FinanceUseCases.settleCard` |
| `loanSettlement` | `ScheduledPayment.settlementEventId` | 支払口座が `-支払額`、負債口座が `-元本`（元本 0 なら負債側の行なし） | `FinanceUseCases.recordPayment`・繰上返済 |
| `installmentPurchase` | `FinanceContract.id`（分割払い計画） | 負債口座に `+principal`。計画ごとにちょうど 1 行 | `FinanceUseCases.registerInstallment` |
| `installmentCancellation` | `FinanceContract.id`（分割払い計画） | 負債口座に負（残元本の解放） | `FinanceUseCases`（分割払いの取消） |

各ユースケースの手順は [06-use-cases.md](06-use-cases.md)。

### 5.4 `BillingUnit`・`BillingInterval`（請求周期）

| `BillingUnit`（raw） | `label` |
| --- | --- |
| `day` | `日` |
| `week` | `週` |
| `month` | `か月` |
| `year` | `年` |

`BillingInterval`（`Codable`）: `count: Int = 1`（1...1200 で有効）、`unit: BillingUnit = .month`。メソッド `date(from:index:)`、計算プロパティ `coverageMonths`、`monthlyEquivalent(_:)` の規則は [04](04-business-rules.md)。

### 5.5 `ContractKind`・`ContractStatus`・`InsuranceDetails`

| `ContractKind`（raw） | `label` |
| --- | --- |
| `subscription` | `サブスクリプション` |
| `insurance` | `保険` |
| `fixedCost` | `その他の固定費` |
| `installment` | `分割払い` |
| `loan` | `ローン` |

| `ContractStatus`（raw） | 意味 |
| --- | --- |
| `active` | 有効 |
| `cancellationPlanned` | 解約予定（支払予定は引き続き生成する） |
| `ended` | 終了。新しい支払予定を作らない。月額換算から除外 |

`InsuranceDetails`（`kind == .insurance` の契約だけが持てる。全プロパティ `var`）:

| プロパティ | 型 | 既定値 | 上限 |
| --- | --- | --- | --- |
| `company` | `String` | `""` | 100 文字 |
| `productName` | `String` | `""` | 100 文字 |
| `insuranceType` | `String` | `""` | 100 文字 |
| `coverage` | `String` | `""` | 2,000 文字 |
| `insuredAmount` | `Int64?` | `nil` | 0 以上 |
| `deductible` | `Int64?` | `nil` | 0 以上 |
| `maturityDate` | `Date?` | `nil` | — |
| `cancellationTerms` | `String` | `""` | 1,000 文字 |
| `reviewDate` | `Date?` | `nil` | — |

### 5.6 `FinanceContract`（契約）

全プロパティ `var`。上限・参照の検査は `FinanceRules.validate`（[04](04-business-rules.md)）。

| プロパティ | 型 | `init` 既定値 | 意味・不変条件 |
| --- | --- | --- | --- |
| `id` | `UUID` | `UUID()` | |
| `seriesId` | `UUID` | `UUID()` | 支払予定の系列 ID。周期・初回支払日・開始日を変えると新しい UUID に替わる（`FinanceUseCases.saveContract`） |
| `name` | `String` | 必須 | 空白だけ不可、100 文字以内 |
| `kind` | `ContractKind` | 必須 | |
| `categoryId` | `UUID` | 必須 | 支出カテゴリ（アーカイブ済みでも可） |
| `expectedAmount` | `Int64` | 必須 | 1 回の予定額。1 以上。分割払い計画では第 1 回の額 |
| `isVariable` | `Bool` | `false` | 変動額。`true` の契約は自動確定しない |
| `interval` | `BillingInterval` | `.init()`（1 か月） | |
| `startDate` | `Date` | 必須 | 対象期間の起点（`coverageStart` の基準）。対応日付範囲内 |
| `firstDueDate` | `Date` | 必須 | 第 0 回の支払日。対応日付範囲内。`startDate` 以後である検査はない |
| `endDate` | `Date?` | `nil` | 設定時 `startDate` 以上。これより後の支払日は生成しない |
| `renewalDate` | `Date?` | `nil` | 更新日。今日〜30 日後なら通知対象 |
| `cancellationDeadline` | `Date?` | `nil` | 解約期限。今日〜30 日後なら通知対象（`renewalDate` より優先） |
| `autoRenew` | `Bool` | `false` | 表示・保存用。ドメイン計算では使わない |
| `automaticallyRecordPayment` | `Bool?` | `nil`（`init` 引数なし、常に `nil` で初期化） | `true` かつ `kind == .subscription`・`!isVariable`・`status != .ended` の契約の当月・期日到来済み予定を自動確定する（`FinanceUseCases.recordAutomaticSubscriptions`） |
| `status` | `ContractStatus` | `.active` | |
| `paymentAccountId` | `UUID?` | `nil` | 支払口座。存在する口座 |
| `liabilityAccountId` | `UUID?` | `nil` | 負債口座（分割払い・ローン）。存在する口座 |
| `necessity` | `String` | `""` | 必要度。100 文字以内 |
| `usageFrequency` | `String` | `""` | 利用頻度。100 文字以内 |
| `memo` | `String` | `""` | 1,000 文字以内 |
| `insurance` | `InsuranceDetails?` | `nil` | `kind == .insurance` のときだけ非 nil を許す |
| `financedAssetId` | `UUID?` | `nil` | 購入した所有物。存在する `OwnedAsset.id` |
| `maximumCycles` | `Int?` | `nil` | 支払回数の上限。1...10,000。分割払い計画では回数（1...1,200） |
| `finalAmount` | `Int64?` | `nil` | 最終回（`cycleIndex == maximumCycles - 1`）の額。1 以上 |
| `principal` | `Int64?` | `nil` | 元本。1 以上 |
| `generationStart` | `Date?` | `nil` | これより前の支払日は生成しない |
| `legacySyncEnabled` | `Bool?` | `nil` | 旧 LifeCost 連携の名残。参照箇所なし |
| `replacedRecurringPlanId` | `UUID?` | `nil` | 置き換えた `RecurringPlan.id`。保存時にその計画を無効化する |
| `legacyDatasetId` | `UUID?` | `nil` | 旧 LifeCost データセット ID。生成する支払予定へ引き継ぐ |
| `totalPayment` | `Int64?` | `nil` | 分割払い計画の支払総額。非 nil のとき「分割払い計画モデル」（以下「計画」）。`principal`・`maximumCycles` と組で使う |
| `bonusMonths` | `[Int]?` | `nil` | ボーナス月（1...12、昇順・重複なし）。計画だけ |
| `bonusAmount` | `Int64?` | `nil` | ボーナス月ごとの加算額。`bonusMonths` と同時に設定・解除 |
| `updatedAt` | `Date` | `Date()` | |

計画（`totalPayment != nil`）の追加不変条件: `kind == .installment`、`principal > 0`、`maximumCycles ∈ 1...1200`、`totalPayment >= principal`、`totalPayment >= maximumCycles`、負債口座（`isLiability`）と支払口座（`bank`・`cash`）が必須（[04](04-business-rules.md) の 5.2）。

### 5.7 `ScheduledPaymentStatus`・`ScheduledPayment`（支払予定）

| `ScheduledPaymentStatus`（raw） | 意味 |
| --- | --- |
| `pending` | 未確定 |
| `recorded` | 記録済み |
| `skipped` | スキップ（支払わない） |
| `cancelled` | 取消（系列変更・契約終了・計画取消） |

`ScheduledPayment`（全プロパティ `var`）:

| プロパティ | 型 | `init` 既定値 | 意味・不変条件 |
| --- | --- | --- | --- |
| `id` | `UUID` | `UUID()` | 生成時に一度だけ採番し、再生成でも維持 |
| `contractId` | `UUID` | 必須 | 契約。契約が無い行は `legacyDatasetId` を持つ旧データだけ |
| `seriesId` | `UUID` | 必須 | 生成時の `FinanceContract.seriesId`。`pending` の行は現在の契約の `seriesId` と一致 |
| `cycleIndex` | `Int` | 必須 | 系列内の回（0 始まり）。0 以上 |
| `dueDate` | `Date` | 必須 | 支払日。対応日付範囲内 |
| `coverageStart` | `Date` | 必須 | この支払が対象とする期間の開始日（`interval.date(from: startDate, index:)`）。計画では `dueDate` と同じ |
| `expectedAmount` | `Int64` | 必須 | 予定額。1 以上 |
| `actualAmount` | `Int64?` | `nil` | 記録した実額。1 以上 |
| `principalAmount` | `Int64?` | `nil` | 記録時の元本（分割払い・ローン）。0 以上 |
| `interestAmount` | `Int64?` | `nil` | 記録時の利息・手数料。0 以上 |
| `status` | `ScheduledPaymentStatus` | `.pending` | |
| `transactionId` | `UUID?` | `nil` | 支出取引。分割払い・ローンでは利息が 1 円以上のときだけ利息分の取引 |
| `settlementEventId` | `UUID?` | `nil` | 分割払い・ローンの精算仕訳（`loanSettlement`）の `eventId` |
| `isOverridden` | `Bool` | `false` | 利用者が予定額・日付を書き換えた。`generatePayments` は上書きしない |
| `legacyDatasetId` | `UUID?` | `nil` | 旧 LifeCost データセット ID |
| `legacySource` | `PaymentRecord?` | `nil` | 旧 LifeCost の元レコード（保持のみ） |
| `plannedPrincipal` | `Int64?` | `nil` | 計画の予定元本。`pending` の計画行では必須（0 以上） |
| `plannedInterest` | `Int64?` | `nil` | 計画の予定利息。`plannedPrincipal + plannedInterest == expectedAmount` |
| `updatedAt` | `Date` | `Date()` | |
| `key`（計算） | `String` | — | `seriesId.uuidString + ":" + String(cycleIndex)`。全体で一意 |

`status == .recorded` ⇔ `transactionId != nil || settlementEventId != nil`。

### 5.8 `OwnedAsset`（所有物）・`AssetRepair`（修理）

`OwnedAsset`（全プロパティ `var`）:

| プロパティ | 型 | `init` 既定値 | 意味・不変条件 |
| --- | --- | --- | --- |
| `id` | `UUID` | `UUID()` | |
| `name` | `String` | 必須 | 空白だけ不可、100 文字以内 |
| `category` | `String` | `"その他"` | 自由文字列。100 文字以内（カテゴリ ID ではない） |
| `purchaseDate` | `Date` | 必須 | 対応日付範囲内。按分の起点月 |
| `purchasePrice` | `Int64` | 必須 | 0 以上 |
| `expectedResidual` | `Int64` | `0` | 想定残価。0 以上 `purchasePrice` 以下 |
| `usefulMonths` | `Int` | 必須 | 使用予定月数。1...1,200 |
| `isUsed` | `Bool` | `false` | 中古。表示用 |
| `releaseDate` / `warrantyEnd` / `supportEnd` | `Date?` | `nil` | 発売日・保証終了・サポート終了。表示用 |
| `saleDate` | `Date?` | `nil` | 売却日。`purchaseDate` 以上。`salePrice` と同時に設定 |
| `salePrice` | `Int64?` | `nil` | 売却額。0 以上 |
| `purchaseTransactionId` / `saleTransactionId` | `UUID?` | `nil` | 存在する取引 |
| `memo` | `String` | `""` | 1,000 文字以内 |
| `legacyDatasetId` | `UUID?` | `nil` | 旧データ |
| `legacyPurchaseMethod` | `String?` | `nil` | 旧データ。参照箇所なし |
| `legacyPaid` | `Bool?` | `nil` | 旧データ。参照箇所なし |
| `updatedAt` | `Date` | `Date()` | |

`AssetRepair`（全プロパティ `var`）: `id: UUID = UUID()`、`assetId: UUID`（存在する所有物）、`date: Date`（対応日付範囲内）、`amount: Int64`（1 以上）、`transactionId: UUID? = nil`（存在する取引）、`memo: String = ""`（1,000 文字以内）。

### 5.9 `FinanceRefund`（返金）

全プロパティ `var`: `id: UUID = UUID()`、`originalTransactionId: UUID`（存在する支出取引）、`date: Date`（対応日付範囲内）、`amount: Int64`（1 以上。同じ取引への返金の累計は元の金額以下: `FinanceUseCases.refund`）、`accountId: UUID? = nil`（存在する口座）、`memo: String = ""`（1,000 文字以内）。

### 5.10 `FinanceState`（統合家計の集約）

`Codable`。全配列の既定値は `[]`。

| プロパティ | 型 | 件数上限 | 一意性 |
| --- | --- | --- | --- |
| `accounts` | `[FinanceAccount]` | 10,000 | `id` |
| `postings` | `[AccountPosting]` | 100,000 | `id` |
| `contracts` | `[FinanceContract]` | 10,000 | `id` |
| `payments` | `[ScheduledPayment]` | 10,000 | `id`、`key` |
| `assets` | `[OwnedAsset]` | 10,000 | `id` |
| `repairs` | `[AssetRepair]` | 10,000 | `id` |
| `refunds` | `[FinanceRefund]` | 10,000 | `id` |
| `importedDatasetIds` | `[UUID]` | — | 値 |

計算プロパティ（バックアップ形式の版判定に使う。`PersonalKakeibo/Infrastructure/BackupFormat.swift`（`decode`））:

| プロパティ | 真になる条件 | 必要な形式 |
| --- | --- | --- |
| `usesInstallmentPlans` | `totalPayment != nil` の契約、`plannedPrincipal` か `plannedInterest` が非 nil の支払予定、`installmentPurchase`・`installmentCancellation` の仕訳のいずれかがある | v5 以上 |
| `usesBonusPlans` | `bonusMonths` か `bonusAmount` が非 nil の契約がある | v6 以上 |

### 5.11 `EffectiveMonth`（実質家計の月額）

定義: `PersonalKakeibo/Domain/FinanceRules.swift`（`EffectiveMonth`）。`contracts: Int64`（契約分）、`assets: Int64`（所有物分）、`total = contracts + assets`（計算。生成時に加算が溢れないことを確認済み）。

## 6. 分割払い・契約の派生値

| 型 | 定義箇所 | プロパティ | 意味 |
| --- | --- | --- | --- |
| `InstallmentPayment` | `PersonalKakeibo/Domain/InstallmentSchedule.swift`（`InstallmentPayment`） | `amount`, `principal`, `interest`（全て `Int64`） | 1 回分の支払額と内訳。`principal + interest == amount`、両方 0 以上 |
| `InstallmentStatus` | `PersonalKakeibo/Domain/InstallmentPlan.swift`（`InstallmentStatus`） | `paidCount: Int`, `remainingCount: Int`, `remainingPayment: Int64`, `remainingPrincipal: Int64` | 記録済み回数・未確定回数・未確定の予定額合計・残元本 |
| `CommitmentOverview` | `PersonalKakeibo/Domain/CommitmentOverview.swift`（`CommitmentOverview`） | `monthlyEstimate: Int64`, `installmentAndLoanDue: Int64`, `unconfirmedSubscriptionCount: Int`, `unconfirmedSubscriptionAmount: Int64`, `total: Int64`, `budgetPercent: Int?`, `exceedsBudget: Bool` | ホームの「今月の予算と固定的な支払い」カード。`total = monthlyEstimate + installmentAndLoanDue`。予算なしで `budgetPercent == nil`・`exceedsBudget == false` |
| `HistoryPaymentRow` | `PersonalKakeibo/Domain/HistoryPayments.swift`（`HistoryPaymentRow`） | `id: UUID`（支払予定の ID）, `contractName: String`, `kind: ContractKind`, `phase: Phase`, `date: Date`, `amount: Int64`, `principal: Int64?`, `interest: Int64?`, `accountName: String?` | 履歴に表示する契約の支払行。取引ではなく、どの合計にも含めない |
| `HistoryPaymentRow.Phase` | 同上 | `scheduled`, `recorded`（raw value なし） | `scheduled`: 当月が支払日の未確定予定（`date` は支払日、`amount` は予定額、内訳 nil）。`recorded`: 当月に精算した分割払い・ローンの記録（`date` は精算日、`amount` は実額、内訳あり） |
| `RecordLink` | `PersonalKakeibo/Domain/RecordLink.swift`（`RecordLink`） | `none`, `simplePayment(ScheduledPayment, FinanceContract)`, `settlementPayment(ScheduledPayment)`, `refunded` | 取引と他レコードの結び付き。取引側には保存せず、支払予定・返金から導く。`isLocked` は `settlementPayment`・`refunded` で `true` |
| `PaymentRevertRefusal` | `PersonalKakeibo/Domain/PaymentRevert.swift`（`PaymentRevertRefusal`） | `notRecorded`, `refunded`, `planChanged`, `notLatest`, `statusNotAllowed` | 記録済み支払を戻せない理由（`Error, LocalizedError`）。文言は下表 |
| `AssetCostEstimate` | `PersonalKakeibo/Domain/AssetCostEstimate.swift`（`AssetCostEstimate`） | `firstMonthly: Int64`, `lastMonthly: Int64`, `months: Int` | 所有物の月々の実質コストの目安（初月と最終月） |

`PaymentRevertRefusal.errorDescription`:

| ケース | 文言 |
| --- | --- |
| `notRecorded` | `この支払いは、記録済みではありません。` |
| `refunded` | `返金の記録があるため、取り消せません。` |
| `planChanged` | `条件の変更・繰上返済・取消をした分割払いの記録は、取り消せません。` |
| `notLatest` | `分割払いの記録は、新しい回から順に取り消してください。` |
| `statusNotAllowed` | `分割払いの記録は、未確定に戻すことだけができます。` |

## 7. 入力補助の型

### 7.1 `QuickSubscription`（サブスクの簡易登録）

定義: `PersonalKakeibo/Domain/QuickSubscription.swift`（`QuickSubscription`）。名前空間 enum。

| `Cycle`（raw） | `label` | `unit` |
| --- | --- | --- |
| `monthly` | `月ごと` | `.month` |
| `yearly` | `年ごと` | `.year` |

入力: `makeContract(name: String, amount: Int64, cycle: Cycle, nextDueDate: Date, categoryId: UUID, id: UUID = UUID())`。出力は `FinanceContract`。`defaultCategory(lastUsed: UUID?, categories: [Category]) -> UUID?`。規則は [04](04-business-rules.md)。

### 7.2 `ContractFilter`（契約一覧の種類フィルタ）

定義: `PersonalKakeibo/Domain/ContractFilter.swift`（`ContractFilter`）。`String` raw、`CaseIterable`、`id = self`。

| ケース（raw） | `label` | 含む `ContractKind` |
| --- | --- | --- |
| `all` | `すべて` | 全て |
| `subscription` | `サブスク` | `subscription` |
| `installmentAndLoan` | `分割・借入` | `installment`, `loan` |
| `insuranceAndOther` | `保険・その他` | `insurance`, `fixedCost` |

`apply(to:)` は入力順を保ったまま絞り込む。

### 7.3 `ReminderSlot`（通知時刻）

定義: `PersonalKakeibo/Domain/ReminderSlot.swift`（`ReminderSlot`）。`Codable`。全プロパティ `var`。

| プロパティ | 型 | 既定値 | 有効範囲 |
| --- | --- | --- | --- |
| `id` | `Int` | 必須 | 0..<3、配列内で一意 |
| `hour` | `Int` | 必須 | 0..<24 |
| `minute` | `Int` | `0` | 0..<60 |
| `isEnabled` | `Bool` | `true` | 有効な枠どうしで `hour*60+minute` が重複しない |

`defaults` = `[ReminderSlot(id: 0, hour: 7), ReminderSlot(id: 1, hour: 12), ReminderSlot(id: 2, hour: 18)]`（7:00・12:00・18:00、全て有効）。`validate` は最大 3 件を許すが、端末設定の保存・読込はちょうど 3 件を要求する（`PersonalKakeibo/Infrastructure/DevicePreferences.swift`）。通知の扱いは [08-widget-and-notifications.md](08-widget-and-notifications.md)。

### 7.4 ウィジェット入力 `WidgetEntryState`

定義: `PersonalKakeibo/Domain/WidgetEntry.swift`。

| `WidgetEntryMode`（raw） | 意味 |
| --- | --- |
| `keypad` | 金額入力 |
| `categories` | カテゴリ選択（選択一覧は 1 ページ 6 件: `PersonalKakeibo/Infrastructure/WidgetEntryStore.swift`） |
| `accounts` | 口座選択 |
| `saved` | 保存完了（取消・次へだけ受け付ける） |

`WidgetEntryState`（`Codable`。全プロパティ `var`）:

| プロパティ | 型 | 既定値 | 意味 |
| --- | --- | --- | --- |
| `sessionID` | `UUID` | `UUID()` | 入力セッション ID。古いタイムラインからの操作を弾く |
| `amount` | `String` | `""` | 入力中の金額（先頭 0 なし、`Int64` に収まる数字列） |
| `categoryID` | `UUID?` | `init(categoryID:)` の引数（既定 `nil`） | 選択カテゴリ |
| `accountID` | `UUID?` | `nil` | 選択口座 |
| `mode` | `WidgetEntryMode` | `.keypad` | |
| `page` | `Int` | `0` | 選択一覧のページ |
| `savedTransaction` | `Transaction?` | `nil` | 直前に保存した取引（取消用） |
| `savedPosting` | `AccountPosting?` | `nil` | 直前に保存した仕訳（取消用） |
| `cancelledSessionID` | `UUID?` | `nil` | 取り消したセッション |

`WidgetEntryAction`（raw = ケース名）: `digit`, `backspace`, `clear`, `categories`, `accounts`, `selectCategory`, `selectAccount`, `previousPage`, `nextPage`, `back`, `save`, `next`, `undo`。`WidgetEntryRepository.performWidgetAction(_:value:sessionID:deviceID:now:)` が処理する。状態遷移は [08-widget-and-notifications.md](08-widget-and-notifications.md)。

### 7.5 `QuickEntryRoute`（クイック入力の URL）

定義: `PersonalKakeibo/Domain/QuickEntryRoute.swift`（`QuickEntryRoute`）。`url = personalkakeibo://quick-entry`。`matches(_:)` が真になる条件: scheme が大文字小文字を無視して `personalkakeibo`、host が大文字小文字を無視して `quick-entry`、path が空か `/`、query・fragment・user・password・port が全て nil。

## 8. 旧 LifeCost 連携の保持データ

旧連携の読込は停止済みで、保存済みデータを保持・検証するだけ（[legacy-import-retirement](../../openspec/specs/legacy-import-retirement/spec.md)）。定義: `PersonalKakeibo/Domain/LifeCostPayments.swift`。

| `ImportedPaymentStatus`（raw） | `pending`, `recorded`, `dismissed`, `cancelled` |
| --- | --- |

`ImportedPayment`（全プロパティ `var`）:

| プロパティ | 型 | 既定値 | 不変条件 |
| --- | --- | --- | --- |
| `id` | `UUID` | `UUID()` | |
| `sourceApp` | `String` | `"LifeCost"` | `"LifeCost"` 固定 |
| `sourceDatasetId` | `UUID` | `init` 引数 `datasetId` | |
| `source` | `PaymentRecord` | 引数 | `PaymentRecord.validate()` を満たす |
| `name` | `String` | `source.name` | 空白だけ不可、100 文字以内 |
| `amount` | `Int64` | `source.amount` | 1 以上 |
| `dueDate` | `String` | `source.dueDate` | `PaymentDates.parse` で解析できる `YYYY-MM-DD` |
| `categoryId` | `UUID` | 引数 | 支出カテゴリ |
| `status` | `ImportedPaymentStatus` | `.pending` | `recorded` ⇔ `transactionId != nil` |
| `transactionId` | `UUID?` | `nil` | 全体で一意。参照先が残っていれば `source == .lifecost` かつ `expense` |
| `importedAt` / `updatedAt` | `Date` | `Date()` | |
| `key`（計算） | `String` | — | `sourceApp + ":" + sourceDatasetId.uuidString + ":" + source.id.uuidString`。全体で一意 |

`init(datasetId:source:categoryId:) throws` は `source.validate()` を通し、`name`・`amount`・`dueDate` のどれかが nil なら `IntegrationError.invalid`。

`LifeCostSetting`（最大 1 件）: `id: UUID = UUID()`、`datasetId: UUID`、`categoryMappings: [String: UUID] = [:]`（キーは空でない分類コード、値は支出カテゴリ）、`updatedAt: Date = Date()`。

`LifeCostValidation.validate(_:)`・`protectRestore(current:next:)` の検査は [05-persistence-and-backup.md](05-persistence-and-backup.md)。

### 8.1 `LifeCostIntegration` パッケージの型

定義: `LocalPackages/LifeCostIntegration/Sources/LifeCostIntegration/PaymentExport.swift`・`PaymentExportCodec.swift`。

| 型 | 内容 |
| --- | --- |
| `IntegrationError` | `invalid`, `unsupported`, `duplicate`, `tooLarge`, `unavailable`, `changed`, `overflow`。文言は [09](09-errors-and-messages.md) |
| `PaymentDates` | 東京グレゴリオ暦。`parse`: `^[0-9]{4}-[0-9]{2}-[0-9]{2}$`、年 1...9999、月 1...12、日 1...31、再整形一致。`string`: `%04d-%02d-%02d`。`timestamp`: ISO 8601（小数秒付き、UTC `Z`）。`occurrence(first:monthOffset:)`: 基準日を保った月加算（0...120,000 か月） |
| `PaymentStatus` | `scheduled`, `cancelled` |
| `PaymentType` | `fixed`, `subscription`, `loan`, `installment` |
| `PaymentRecord` | `sourceItemId: UUID`, `paymentOccurrenceId: UUID`（= `id`）, `revision: Int64`（1 以上）, `status`, `updatedAt: String`（ISO 8601）, `name`, `amount`, `currency`（`"JPY"`）, `dueDate`, `category`, `paymentType`, `syncEnabled`（いずれも省略可）。`scheduled` は省略可項目が全て必須、`cancelled` は全て nil |
| `PaymentExport` | `schemaVersion = 1`, `sourceApp = "LifeCost"`, `sourceDatasetId`, `exportId`, `exportedAt`, `coverageStart`, `coverageEndExclusive`（どちらも月初、start < end）, `payments`（最大 10,000、ID 一意） |
| `PaymentExportCodec` / `IntegerJSON` | JSON 上限 10 MiB。数値トークンに `.`・`e`・`E` を含む JSON を拒否 |
| `CheckedMoney` | `add`・`sum`。溢れると `IntegrationError.overflow` |

ドメインが直接使うのは `PaymentRecord`（`ScheduledPayment.legacySource`・`ImportedPayment.source`）、`PaymentDates.parse`、`IntegrationError`。

## 9. リポジトリ境界とスナップショット

定義: `PersonalKakeibo/Domain/Repositories.swift`。全 protocol は `@MainActor`。

| protocol | メソッド |
| --- | --- |
| `TransactionRepository` | `save`, `find(id:)`, `transactions(in: Range<Date>, categoryId: UUID?)`（開始を含み終了を含まない）, `delete(id:)`, `allTransactions()` |
| `CategoryRepository` | `allCategories()`, `categories(type:)`, `save`, `reorder(ids:)`, `setArchived(id:archived:)` |
| `BudgetRepository` | `budget(monthKey:)`, `save`, `allBudgets()` |
| `BackupRepository` | `snapshot()`, `apply(_:expecting:)`（検証済みスナップショットを 1 回の保存で適用し、失敗時は元のまま）, `revertRecordedPayment(id:to:)`（記録済み支払の取引・仕訳・精算を消し、`pending` か `skipped` に戻す） |
| `PlanningRepository` | 4.5 節 |
| `WidgetEntryRepository` | 7.4 節 |

`BackupSnapshot`（`Equatable`。`Codable` ではない。ファイル形式は `BackupFile` が担う）:

| プロパティ | 型 | `init` 既定値 |
| --- | --- | --- |
| `transactions` | `[Transaction]` | 必須 |
| `categories` | `[Category]` | 必須 |
| `budgets` | `[Budget]` | 必須 |
| `categoryBudgets` | `[CategoryBudget]` | `[]` |
| `recurringPlans` | `[RecurringPlan]` | `[]` |
| `occurrences` | `[PlanOccurrence]` | `[]` |
| `importedPayments` | `[ImportedPayment]` | `[]` |
| `lifeCostSettings` | `[LifeCostSetting]` | `[]` |
| `finance` | `FinanceState` | `FinanceState()` |

スナップショット全体の ID は種類をまたいで一意（`transactions`〜`lifeCostSettings` の `id` を連結して検査: `BackupFormat.validate`）。

## 10. エンティティ関連

矢印は「参照する側 → 参照される側」の ID。`Budget` は `monthKey` で月に結び付き、他エンティティを参照しない。

```mermaid
erDiagram
    CATEGORY ||--o{ TRANSACTION : "categoryId"
    CATEGORY ||--o| CATEGORY_BUDGET : "categoryId"
    CATEGORY ||--o{ RECURRING_PLAN : "categoryId"
    RECURRING_PLAN ||--o{ PLAN_OCCURRENCE : "planId"
    TRANSACTION |o--o| PLAN_OCCURRENCE : "transactionId"
    FINANCE_ACCOUNT ||--o{ ACCOUNT_POSTING : "accountId"
    TRANSACTION |o--o{ ACCOUNT_POSTING : "eventId (kind=transaction)"
    FINANCE_REFUND |o--o{ ACCOUNT_POSTING : "eventId (kind=refund)"
    FINANCE_CONTRACT |o--o{ ACCOUNT_POSTING : "eventId (installmentPurchase/Cancellation)"
    SCHEDULED_PAYMENT |o--o{ ACCOUNT_POSTING : "settlementEventId = eventId (loanSettlement)"
    CATEGORY ||--o{ FINANCE_CONTRACT : "categoryId"
    FINANCE_ACCOUNT |o--o{ FINANCE_CONTRACT : "paymentAccountId"
    FINANCE_ACCOUNT |o--o{ FINANCE_CONTRACT : "liabilityAccountId"
    OWNED_ASSET |o--o{ FINANCE_CONTRACT : "financedAssetId"
    RECURRING_PLAN |o--o{ FINANCE_CONTRACT : "replacedRecurringPlanId"
    FINANCE_CONTRACT |o--o{ SCHEDULED_PAYMENT : "contractId + seriesId"
    TRANSACTION |o--o| SCHEDULED_PAYMENT : "transactionId"
    TRANSACTION |o--o| OWNED_ASSET : "purchaseTransactionId / saleTransactionId"
    OWNED_ASSET ||--o{ ASSET_REPAIR : "assetId"
    TRANSACTION |o--o| ASSET_REPAIR : "transactionId"
    TRANSACTION ||--o{ FINANCE_REFUND : "originalTransactionId"
    FINANCE_ACCOUNT |o--o{ FINANCE_REFUND : "accountId"
    CATEGORY ||--o{ IMPORTED_PAYMENT : "categoryId"
    TRANSACTION |o--o| IMPORTED_PAYMENT : "transactionId"
    CATEGORY |o--o{ LIFECOST_SETTING : "categoryMappings 値"
```

参照の強さ:

| 参照 | 欠落時の扱い | 検査箇所 |
| --- | --- | --- |
| `Transaction.categoryId` | 保存不可（`missingCategory`） | `AmountValidator.validate` |
| `AccountPosting.accountId` | `FinanceError.invalid` | `FinanceRules.validate` |
| `AccountPosting.eventId`（`transaction`・`refund`） | `FinanceError.missing` | `FinanceRules.validate` |
| `AccountPosting.eventId`（`installmentPurchase`・`installmentCancellation`） | 計画（`totalPayment != nil`）の契約でなければ `FinanceError.missing` | `FinanceRules.validateInstallmentPlans` |
| `AccountPosting.eventId`（`transfer`・`cardSettlement`） | 参照先なし（対の行で共有） | — |
| `ScheduledPayment.contractId` | `legacyDatasetId` があれば許容、なければ `invalid` | `FinanceRules.validate` |
| `ScheduledPayment.transactionId` | `FinanceError.missing` | `FinanceRules.validate` |
| `ScheduledPayment.settlementEventId` | 同じ `eventId` の `loanSettlement` 仕訳が無ければ `missing` | `FinanceRules.validate` |
| `PlanOccurrence.transactionId` | 取引削除後も残す（許容） | `BackupFormat.validate` |
| `ImportedPayment.transactionId` | 取引削除後も残す（許容） | `LifeCostValidation.validate` |
| `WidgetEntryState.categoryID`・`accountID` | 保存時に検査（ドメイン外） | `WidgetEntryStore` |

## 11. 未確定・コードから読めない事項

- `TransactionSource.receipt` を生成する処理は現行コードに無い。将来の用途はコードから読めない。
- `FinanceContract.autoRenew`・`InsuranceDetails.maturityDate`・`reviewDate`・`OwnedAsset.isUsed`・`releaseDate`・`warrantyEnd`・`supportEnd` は画面の入力・表示でだけ使い、ドメイン規則を持たない。
- `FinanceContract.legacySyncEnabled`・`OwnedAsset.legacyPurchaseMethod`・`legacyPaid`・`FinanceState.importedDatasetIds` は一意性検査以外で参照されない。値の意味（旧 LifeCost のどの項目に対応するか）はコードから確定できない。
- `FinanceContract.firstDueDate >= startDate` は検査されない。意図的かどうかはコードから読めない。

## 関連

- [README.md](README.md)
- [01-system-overview.md](01-system-overview.md)
- [02-architecture.md](02-architecture.md)
- [04-business-rules.md](04-business-rules.md)
- [05-persistence-and-backup.md](05-persistence-and-backup.md)
- [06-use-cases.md](06-use-cases.md)
- [07-screens-and-navigation.md](07-screens-and-navigation.md)
- [08-widget-and-notifications.md](08-widget-and-notifications.md)
- [09-errors-and-messages.md](09-errors-and-messages.md)
- [10-build-test-ci-release.md](10-build-test-ci-release.md)
- [11-traceability.md](11-traceability.md)
