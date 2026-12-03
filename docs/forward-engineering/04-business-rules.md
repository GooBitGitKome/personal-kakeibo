# 04 業務規則と計算

この文書の範囲: `PersonalKakeibo/Domain/` が実装する全ての検査・計算・導出規則を、式・上限値・端数処理・並び順・エラーの単位で定義する。型とプロパティの定義は [03-domain-model.md](03-domain-model.md)、規則を呼び出す操作の手順は [06-use-cases.md](06-use-cases.md) に置く。
要求（何を満たすべきか）は OpenSpec の各 spec にあり、ここでは「コードがどう計算するか」だけを書く。各節の冒頭に対応する spec を示す。

## 1. 整数演算の方針

### 1.1 加算の検査関数

| 関数 | 溢れたときのエラー | 定義箇所 |
| --- | --- | --- |
| `FinanceRules.add(_:_:)` | `FinanceError.overflow` | `PersonalKakeibo/Domain/FinanceRules.swift`（`FinanceRules.add`） |
| `checkedAdd`（private） | `KakeiboError.overflow` | `PersonalKakeibo/Domain/Calculations.swift`（`checkedAdd`） |
| `CheckedMoney.add`・`sum` | `IntegrationError.overflow` | `LocalPackages/LifeCostIntegration/Sources/LifeCostIntegration/PaymentExport.swift`（`CheckedMoney`） |

いずれも `Int64.addingReportingOverflow` で判定する。減算は負数の加算（`add(a, -b)`）で表す箇所が多い。

### 1.2 検査しない演算（Swift の算術トラップに任せる箇所）

次の演算は `-`・`+` 演算子を直接使う。Swift ではオーバーフロー時にプロセスが停止する。実際の入力範囲では溢れないが、再実装時は同じ前提を置くか検査を足すかを決める。

| 箇所 | 式 |
| --- | --- |
| `Planning.remaining` | `dailyAmount - 日の支出`、`monthlyAmount - 月の支出` |
| `FinanceState.installmentStatus` | `principal - settledPrincipal` |
| `FinanceRules.allocatedYen` 内の `cumulative` | `part + months / 2`（`part` 自体は検査済み） |
| `BonusSchedule.amounts` | `total - bonusTotal`、`monthlyTotal - base * count`（事前条件で安全） |
| `InstallmentSchedule.split` | `paid += amount`（合計を検査済みなので安全） |

### 1.3 重複キーの前提

`Dictionary(uniqueKeysWithValues:)` は重複キーで停止する。次の関数は入力の ID が一意であることを前提とする。

| 関数 | 一意であるべき入力 |
| --- | --- |
| `MonthlySummary.calculate` | `transactions` の `id` |
| `FinanceRules.validate` | `categories` の `id`（`state` 側は関数内で先に検査する） |
| `FinanceRules.generatePayments` | `payments` の `key` |
| `FinanceRules.effectiveMonth` | `contracts` の `id` |

`commitmentOverview`・`historyPayments` は重複時に最初の要素を採る（`uniquingKeysWith: { first, _ in first }`）。

### 1.4 端数処理の一覧

| 用途 | 方式 | 節 |
| --- | --- | --- |
| 日額予算の目安 | 月額 ÷ 当月日数、切り捨て | 4.1 |
| 月をまたぐ按分（契約の対象期間・所有物・修理） | 累積四捨五入（半分は切り上げ）、各回は `floor` か `floor+1` | 7 |
| 分割払いの各回の額 | `floor(total / cycles)`、余りは最終回 | 10.1 |
| 分割払いの利息配分 | 累積比例配分を四捨五入（半分は切り上げ） | 10.1 |
| 月額換算の合計（ホーム） | `Decimal` で合計後、`NSDecimalRound(..., 0, .plain)`（半分は切り上げ） | 12 |
| 予算に対する割合 | `Double` で `total / budget * 100` を `.rounded()`（半分は 0 から遠い方） | 12 |

## 2. 金額入力の検査

関連 spec: なし（MVP 由来）。[開発仕様書「4 入力と計算」](../development-specification.md)。

### 2.1 `AmountValidator.parse(_ text: String) throws -> Int64`

定義: `PersonalKakeibo/Domain/Calculations.swift`（`AmountValidator.parse`）。次を全て満たすと値を返し、満たさないと `KakeiboError.invalidAmount`。

| 条件 | 受理しない例 |
| --- | --- |
| 空でない | `""` |
| 全バイトが ASCII `0`〜`9`（UTF-8 で 48...57） | `-1`、`1,000`、`１０`（全角）、` 1`、`1.5` |
| `Int64(text)` が成功（最大 `9223372036854775807`） | `9223372036854775808` |
| 値が 1 以上 | `0`、`000` |

先頭の 0 は許す（`007` → 7）。手入力欄は 19 文字を超える追記を受け付けない（`PersonalKakeibo/Presentation/KakeiboViewModel.swift`（`appendAmount`））。

### 2.2 `AmountValidator.validate(_:category:previous:)`

定義: `Calculations.swift`（`AmountValidator.validate`）。上から順に判定し、最初に失敗した項目のエラーを投げる。

| 順 | 条件 | エラー |
| --- | --- | --- |
| 1 | `transaction.amount > 0` | `KakeiboError.invalidAmount` |
| 2 | `category` が非 nil かつ `category.id == transaction.categoryId` | `KakeiboError.missingCategory` |
| 3 | `category.type == transaction.type` | `KakeiboError.categoryTypeMismatch` |
| 4 | `category.isArchived` のとき、`previous` が非 nil で `previous.id == transaction.id`・`previous.categoryId == category.id`・`previous.type == transaction.type` | `KakeiboError.archivedCategory` |

規則 4 により、アーカイブ済みカテゴリは「既存の取引を同じカテゴリ・同じ区分のまま更新する」場合だけ使える。バックアップ検証と繰り返し収支（無効な計画）は `previous` に自分自身を渡して既存参照を許す（`PersonalKakeibo/Infrastructure/BackupFormat.swift`（`validate`）、`PersonalKakeibo/Application/PlanningUseCases.swift`（`savePlan`））。

### 2.3 その他の入力上限（ドメイン外で検査）

| 項目 | 上限 | エラー | 定義箇所 |
| --- | --- | --- | --- |
| 取引・計画のメモ | 1,000 文字（`String.count`） | `KakeiboError.invalidMemo`（画面経由は `StoreError.invalidData`） | `TransactionUseCases`・`PlanningUseCases`・`KakeiboViewModel.save` |
| カテゴリ名 | 前後の空白・改行を除き 1〜40 文字 | `KakeiboError.invalidCategoryName` | `PersonalKakeibo/Application/SettingsUseCases.swift`（`validatedName`） |
| 月間予算 | `AmountValidator.parse` を通る値（1 以上） | `KakeiboError.invalidAmount` | `SettingsUseCases.setBudget` |
| カテゴリ別予算 | 空欄は nil、それ以外は `AmountValidator.parse` | `KakeiboError.invalidAmount` | `PlanningUseCases.setBudget` |

## 3. 年月と日付範囲

定義: `PersonalKakeibo/Domain/Month.swift`（`Month`）、`PersonalKakeibo/Domain/Planning.swift`（`Planning.isSupportedDate`）。

- 月の範囲は東京の月初 0:00 以上、翌月初 0:00 未満（`Month.range`）。全ての月集計・月判定はこの半開区間で行う。
- ある日時が属する月は `Month(date:)`。`Month(date: a) == Month(date: b)` で同月判定する。
- 月キーは `YYYY-MM`（4 桁・2 桁ゼロ埋め）。解析規則は [03](03-domain-model.md) の 2 節。
- 対応日付範囲は `[0001-01-01 00:00 JST, 10000-01-01 00:00 JST)`。`Planning.isSupportedDate(date)` はこの範囲内で `true`。
- 月の差は `Month.calendar.dateComponents([.month], from: Month(date: a).start, to: Month(date: b).start).month`（`FinanceRules.monthOffset`、nil のとき `Int.min`）。日付の「日」は差に影響しない。

## 4. 月間集計・予算・繰り返し収支

関連 spec: [monthly-commitment-overview](../../openspec/specs/monthly-commitment-overview/spec.md)（ホームの予算表示）。MVP の式は [開発仕様書「月間集計」「予算計算」](../development-specification.md)。

### 4.1 `MonthlySummary.calculate(_:in:refunds:)`

定義: `Calculations.swift`（`MonthlySummary.calculate`）。

1. `range.contains(occurredAt)` の取引だけを対象にする。対象の取引の `amount <= 0` は `KakeiboError.invalidAmount`。
2. `income` = 対象の `income` の `amount` 合計。`expense` = 対象の `expense` の `amount` 合計。`expensesByCategory[categoryId]` = 支出をカテゴリ別に合計。
3. 返金: `range.contains(refund.date)` の返金ごとに、元取引を `transactions` 全体（範囲外も含む）から `originalTransactionId` で引く。`refund.amount > 0`、元取引が存在、元取引が `expense` のどれかを満たさないと `FinanceError.invalid`。`expense -= refund.amount`、`expensesByCategory[元取引の categoryId] -= refund.amount`。
4. `balance = income - expense`。
5. 加算・減算の溢れは全て `KakeiboError.overflow`。

返金は「返金日の月」の支出を減らす。元取引が前月でも返金日の月で差し引くため、`expense` やカテゴリ別の値は負になりうる。この返金の扱いは開発仕様書に無く、コードで追加された規則。

### 4.2 月間予算の表示値

月間予算は `Budget.amount`（その月の `monthKey` の 1 件）。ドメインに専用関数はなく、画面で次を計算する（`PersonalKakeibo/Presentation/CommitmentCard.swift`、`PersonalKakeibo/Presentation/MonthlyBudgetEditor.swift`）。

| 表示 | 式 |
| --- | --- |
| 使用額 | `MonthlySummary.expense`（返金差引後） |
| 残額 | `budget.amount - summary.expense`（超過時は負） |
| 使用率 | `Double(expense) / Double(budget.amount) * 100`、小数 1 桁表示（`MonthlyBudgetEditor`） |
| 進捗バー | `min(1, Double(expense) / Double(budget.amount))` |

### 4.3 `Planning.dailyEstimate(budget:date:) -> Int64?`

定義: `Planning.swift`（`Planning.dailyEstimate`）。

1. `dailyAmount` があればそれを返す。
2. なければ `monthlyAmount` が必要。`date` が対応日付範囲外なら nil。
3. `monthlyAmount / (date を含む東京の月の日数)`（`Int64` 除算、正の値なので切り捨て）。例: 月額 31,000 円・4 月（30 日）→ 1,033 円。
4. どちらも無ければ nil。

### 4.4 `Planning.remaining(budget:transactions:date:refunds:)`

定義: `Planning.swift`（`Planning.remaining`）。

- 対象取引 = `type == .expense` かつ `categoryId == budget.categoryId`。対象返金 = 元取引が対象取引に含まれる返金。
- 日の支出 = `MonthlySummary.calculate(対象取引, in: 東京の date の 0:00..<翌日 0:00, refunds: 対象返金).expense`。
- 月の支出 = 同じく `Month(date: date).range` で計算。
- 戻り値 `(daily: dailyAmount.map { $0 - 日の支出 }, monthly: monthlyAmount.map { $0 - 月の支出 })`。予算が nil の側は nil。
- 翌日の算出に失敗すると `KakeiboError.invalidMonth`。

### 4.5 `RecurringPlan.date(at index: Int) -> Date?`

定義: `Planning.swift`（`RecurringPlan.date`）。`index < 0` または `startDate` が対応日付範囲外なら nil。起点 `s = startOfDay(startDate)`（東京）。

| `recurrence` | 第 `index` 回の日付 |
| --- | --- |
| `daily` | `s + index 日` |
| `weekly` | `s + index×7 日`（`index×7` が `Int` で溢れたら nil） |
| `monthly` | `Month(s).start` に `index` か月足した月の、`min(s の日, その月の日数)` 日 |

月次は毎回「元の開始日の日」を基準にする。例: 1 月 31 日開始 → 2 月 28 日（閏年は 29 日）→ 3 月 31 日。前回の結果から足さないので、2 月で 28 日に縮んでも 3 月は 31 日に戻る。

### 4.6 `Planning.pending(plans:occurrences:through:limit:) -> [DuePlan]`

定義: `Planning.swift`（`Planning.pending`）。既定 `limit = 200`。

1. `limit <= 0` または `today` が対応日付範囲外なら `[]`。
2. 処理済みキー集合 = `occurrences` の `key`（`recorded`・`skipped` の両方）。
3. `end = startOfDay(today)`（東京）。
4. `isEnabled` の計画ごとに `index = 0, 1, 2, …` で `date(at:)` を求め、`date <= end` の間繰り返す。キー `PlanOccurrence.key(planId:date:)` が処理済みでなければ結果に追加する。計画ごとの未処理件数が `limit` に達したらその計画の走査をやめる。
5. 全計画の結果を `date` 昇順、同日は `id`（キー文字列）の辞書順で並べ、先頭 `limit` 件を返す。

古い未処理を捨てない（記録・スキップするまで残る）。表示件数だけを `limit` で絞る。

## 5. 請求周期 `BillingInterval`

関連 spec: [monthly-commitment-overview](../../openspec/specs/monthly-commitment-overview/spec.md)（月額換算）、[subscription-quick-registration](../../openspec/specs/subscription-quick-registration/spec.md)。定義: `PersonalKakeibo/Domain/IntegratedFinance.swift`（`BillingInterval`）。

### 5.1 `date(from anchor: Date, index: Int) throws -> Date`

| 手順 | 内容 |
| --- | --- |
| 1 | `count ∈ 1...1200` かつ `index ∈ 0...10000`。外れたら `FinanceError.invalid` |
| 2 | `product = count × index`。`Int` で溢れたら `FinanceError.overflow` |
| 3 | `start = startOfDay(anchor)`（東京） |
| 4a | `day`・`week`: `start + product × (week なら 7、day なら 1) 日` |
| 4b | `month`・`year`: `months = product × (year なら 12、month なら 1)`。`Month(start).start + months か月` の月の `min(start の日, その月の日数)` 日 |
| 5 | 乗算の溢れ・暦計算の失敗は `FinanceError.invalid` |

結果は東京の 0:00。月末の扱いは 4.5 節と同じく元の日を基準に毎回切り詰める。

| 例 | 結果 |
| --- | --- |
| 毎月、基準 2025-01-31、`index` 1 / 2 | 2025-02-28 / 2025-03-31 |
| 毎年、基準 2024-02-29、`index` 1 / 4 | 2025-02-28 / 2028-02-29 |
| 2 週ごと、基準 2026-01-01、`index` 3 | 2026-02-12（42 日後） |

（例の前 2 行は `Tests/PersonalKakeiboDomainTests/FinanceRulesTests.swift` の期待値）

### 5.2 `coverageMonths: Int?`

| `unit` | 値 |
| --- | --- |
| `day`・`week` | nil（月で按分しない） |
| `month` | `count` |
| `year` | `count × 12` |

### 5.3 `monthlyEquivalent(_ amount: Int64) throws -> Decimal`

`amount >= 0` かつ `count ∈ 1...1200` でなければ `FinanceError.invalid`。

| `unit` | 式（`Decimal`） | 例 |
| --- | --- | --- |
| `day` | `amount × 146097 / (400 × 12 × count)` | 毎日 100 円 → 3043.6875 |
| `week` | `amount × 146097 / (400 × 12 × 7 × count)` | 毎週 1,000 円 → 4348.125 |
| `month` | `amount / count` | 3 か月ごと 3,000 円 → 1000 |
| `year` | `amount / (12 × count)` | 毎年 12,000 円 → 1000 |

146097 / 4800 = 30.436875 はグレゴリオ暦 400 年の平均月日数。比較用の目安で、実際の月への配分（7 節）とは別。

### 5.4 `FinanceRules.monthlyContractTotal(_:) -> Decimal`

定義: `FinanceRules.swift`（`FinanceRules.monthlyContractTotal`）。`status != .ended` の全契約（全種類）の `monthlyEquivalent(expectedAmount)` を `Decimal` のまま合計する。丸めない。契約一覧の合計表示に使う（`PersonalKakeibo/Presentation/FinanceContractsView.swift`）。ホームの目安（12 節）は種類で絞り、円に丸める点が違う。

## 6. 統合家計の整合検査 `FinanceRules.validate`

関連 spec: [installment-payments](../../openspec/specs/installment-payments/spec.md)・[bonus-payments](../../openspec/specs/bonus-payments/spec.md)（計画の検査）、[recorded-payment-corrections](../../openspec/specs/recorded-payment-corrections/spec.md)。定義: `FinanceRules.swift`（`FinanceRules.validate`、`validateInstallmentPlans`）。

`validate(_ state: FinanceState, categories: [Category], transactions: [Transaction]) throws` は、統合家計を変更する全ての保存の直前（`PersonalKakeibo/Application/FinanceUseCases.swift`（`apply`・`ensurePayments`））と、バックアップ・保存データの検証（`BackupFormat.validate`）で呼ぶ。上から順に判定し、最初の失敗で投げる。「文字数」は `String.count`（書記素クラスタ数）。「空白だけ不可」は `.whitespacesAndNewlines` を除いて空でないこと。

### 6.1 件数と一意性（全て `FinanceError.duplicate`）

| # | 条件 |
| --- | --- |
| V1 | `accounts.count <= 10_000` |
| V2 | `postings.count <= 100_000` |
| V3 | `contracts.count <= 10_000` |
| V4 | `payments.count <= 10_000` |
| V5 | `assets.count <= 10_000` |
| V6 | `repairs.count <= 10_000` |
| V7 | `refunds.count <= 10_000` |
| V8–V14 | `accounts`・`postings`・`contracts`・`payments`・`assets`・`repairs`・`refunds` のそれぞれで `id` が一意 |
| V15 | `payments` の `key`（`seriesId:cycleIndex`）が一意 |
| V16 | `importedDatasetIds` が一意 |

件数超過も `duplicate` になる（同じ `guard` にまとめられている）。

### 6.2 口座（全て `FinanceError.invalid`）

| # | 条件 |
| --- | --- |
| V17 | `name` が空白だけでない |
| V18 | `name.count <= 100` |
| V19 | `openingBalance >= 0` |
| V20 | `openingDate` が対応日付範囲内 |

### 6.3 仕訳

| # | 条件 | エラー |
| --- | --- | --- |
| V21 | `accountId` が存在する口座 | `invalid` |
| V22 | `amount != 0` | `invalid` |
| V23 | `date` が対応日付範囲内 | `invalid` |
| V24 | `kind == .transaction` なら `eventId` が `transactions` の ID | `missing` |
| V25 | `kind == .refund` なら `eventId` が `refunds` の ID | `missing` |

### 6.4 契約

V26–V44 は 1 つの `guard`（全て `FinanceError.invalid`）。

| # | 条件 |
| --- | --- |
| V26 | `name` が空白だけでない |
| V27 | `name.count <= 100` |
| V28 | `expectedAmount > 0` |
| V29 | `memo.count <= 1_000` |
| V30 | `necessity.count <= 100` |
| V31 | `usageFrequency.count <= 100` |
| V32 | `categoryId` のカテゴリが存在し `type == .expense`（アーカイブ済みも可） |
| V33 | `startDate` が対応日付範囲内 |
| V34 | `firstDueDate` が対応日付範囲内 |
| V35 | `endDate` があれば `endDate >= startDate` |
| V36 | `paymentAccountId` があれば存在する口座 |
| V37 | `liabilityAccountId` があれば存在する口座 |
| V38 | `financedAssetId` があれば存在する所有物 |
| V39 | `maximumCycles` があれば `1...10_000` |
| V40 | `finalAmount` があれば `> 0` |
| V41 | `principal` があれば `> 0` |
| V42 | `kind == .insurance` でなければ `insurance == nil` |
| V43 | `interval.date(from: firstDueDate, index: 1)` が成功（`count ∉ 1...1200` は `invalid`、乗算の溢れは `overflow`） |
| V44 | `insurance` があれば `company`・`productName`・`insuranceType` が各 100 文字以内、`coverage` 2,000 文字以内、`cancellationTerms` 1,000 文字以内、`insuredAmount`・`deductible` があれば 0 以上 |

### 6.5 支払予定

| # | 条件 | エラー |
| --- | --- | --- |
| V45 | `cycleIndex >= 0` | `invalid` |
| V46 | `expectedAmount > 0` | `invalid` |
| V47 | `actualAmount` があれば `> 0` | `invalid` |
| V48 | `principalAmount` があれば `>= 0` | `invalid` |
| V49 | `interestAmount` があれば `>= 0` | `invalid` |
| V50 | `dueDate` が対応日付範囲内 | `invalid` |
| V51 | `coverageStart` が対応日付範囲内 | `invalid` |
| V52 | `(status == .recorded) == (transactionId != nil \|\| settlementEventId != nil)` | `invalid` |
| V53 | 契約が存在する、または `legacyDatasetId != nil` | `invalid` |
| V54 | 契約が存在するとき、`seriesId == contract.seriesId` または `status != .pending` | `invalid` |
| V55 | `transactionId` があれば、その取引が存在する | `missing` |
| V56 | 同上の取引が `type == .expense` | `invalid` |
| V57 | `settlementEventId` があれば、`eventId` が同じで `kind == .loanSettlement` の仕訳が存在する | `missing` |

### 6.6 分割払い計画（`validateInstallmentPlans`）

契約ごとに次を判定する。

| # | 対象 | 条件 | エラー |
| --- | --- | --- | --- |
| V58 | `bonusMonths` か `bonusAmount` のどちらかが非 nil の契約 | 両方が非 nil、`totalPayment` が非 nil、`bonusMonths` が空でない、`bonusMonths == Array(Set(bonusMonths)).sorted()`（昇順・重複なし）、各月が 1...12、`bonusAmount >= 1`、`bonusAmount <= totalPayment` | `invalid` |
| V59 | `totalPayment != nil` の契約（以下この表は全て計画） | `kind == .installment` | `invalid` |
| V60 | | `principal` があり `> 0` | `invalid` |
| V61 | | `maximumCycles` があり `1...1_200` | `invalid` |
| V62 | | `totalPayment >= principal` | `invalid` |
| V63 | | `totalPayment >= maximumCycles` | `invalid` |
| V64 | | `liabilityAccountId` があり、その口座の `kind.isLiability` | `invalid` |
| V65 | | `paymentAccountId` があり、その口座の `kind` が `bank` か `cash` | `invalid` |
| V66 | | `eventId == contract.id` かつ `kind == .installmentPurchase` の仕訳がちょうど 1 件、その `accountId == liabilityAccountId`、`amount == principal` | `invalid` |
| V67 | | 記録済み元本 = この計画の `recorded` の支払の `principalAmount ?? 0` の合計（溢れは `overflow`） | — |
| V68 | | この計画の `pending` の支払ごとに `plannedPrincipal`・`plannedInterest` が非 nil、どちらも 0 以上、`plannedPrincipal + plannedInterest == expectedAmount` | `invalid` |
| V69 | | `eventId == contract.id` かつ `kind == .installmentCancellation` の仕訳ごとに `accountId == liabilityAccountId`、`amount < 0`。解放元本 = `-amount` の合計 | `invalid` |
| V70 | | `記録済み元本 + 解放元本 <= principal` | `invalid` |
| V71 | 全仕訳 | `kind` が `installmentPurchase` か `installmentCancellation` なら、`eventId` が `totalPayment != nil` の契約の ID | `missing` |

### 6.7 所有物（全て `FinanceError.invalid`）

| # | 条件 |
| --- | --- |
| V72 | `name` が空白だけでない、`name.count <= 100` |
| V73 | `category.count <= 100`、`memo.count <= 1_000` |
| V74 | `purchasePrice >= 0`、`expectedResidual >= 0`、`expectedResidual <= purchasePrice` |
| V75 | `usefulMonths ∈ 1...1_200` |
| V76 | `purchaseDate` が対応日付範囲内 |
| V77 | `saleDate` があれば `saleDate >= purchaseDate` |
| V78 | `(saleDate == nil) == (salePrice == nil)` |
| V79 | `salePrice` があれば `>= 0` |
| V80 | `purchaseTransactionId`・`saleTransactionId` があれば存在する取引 |

### 6.8 修理・返金（全て `FinanceError.invalid`）

| # | 対象 | 条件 |
| --- | --- | --- |
| V81 | 修理 | `assetId` が存在する所有物、`amount > 0`、`memo.count <= 1_000`、`date` が対応日付範囲内、`transactionId` があれば存在する取引 |
| V82 | 返金 | `amount > 0`、`memo.count <= 1_000`、`date` が対応日付範囲内、`originalTransactionId` が存在する `expense` の取引、`accountId` があれば存在する口座 |

### 6.9 `validate` が検査しないこと

- 参照先の口座・カテゴリがアーカイブ済みかどうか（新規の記帳先としての可否はユースケースが検査）。
- 仕訳の `date` が口座の `openingDate` 以後かどうか（残高計算では期首前の仕訳を無視する: 9 節）。
- `firstDueDate >= startDate`、支払予定の日付と契約の周期の一致。
- 同じ取引への返金の累計が元の金額以下であること（`FinanceUseCases.refund` が検査）。
- 修理日が購入日以後であること。
- 取引とカテゴリの整合（`AmountValidator.validate`・`BackupFormat.validate` が検査）。

## 7. 按分 `FinanceRules.allocatedYen`

関連 spec: [installment-payments](../../openspec/specs/installment-payments/spec.md)（実質コスト）。定義: `FinanceRules.swift`（`FinanceRules.allocatedYen`）。

`allocatedYen(_ total: Int64, months: Int, index: Int) throws -> Int64` は、`total` 円を `months` 回に分けたときの第 `index` 回（0 始まり）の額を返す。`total >= 0`、`months > 0`、`0 <= index < months` でなければ `FinanceError.invalid`。

```
base      = total / months          // 切り捨て
remainder = total % months
cumulative(c) = base × c + floor((remainder × c + floor(months / 2)) / months)
share(index)  = cumulative(index + 1) − cumulative(index)
```

`base × c`・`remainder × c` の溢れと加算の溢れは `FinanceError.overflow`。

性質:

- `cumulative(c)` は `total × c / months` を四捨五入（ちょうど半分は切り上げ）した値。
- 各回は `base` か `base + 1`。`base + 1` になる回はちょうど `remainder` 回。
- 全回の合計は `cumulative(months) = total`（1 円も失わない）。

計算例 1: `total = 10`、`months = 4`（`base = 2`、`remainder = 2`、`floor(months/2) = 2`）

| c | `remainder×c + 2` | `÷4` 切り捨て | `cumulative(c)` | 回 | 額 |
| --- | --- | --- | --- | --- | --- |
| 0 | 2 | 0 | 0 | — | — |
| 1 | 4 | 1 | 3 | index 0 | 3 |
| 2 | 6 | 1 | 5 | index 1 | 2 |
| 3 | 8 | 2 | 8 | index 2 | 3 |
| 4 | 10 | 2 | 10 | index 3 | 2 |

結果 `[3, 2, 3, 2]`、合計 10（`Tests/PersonalKakeiboDomainTests/AssetCostEstimateTests.swift` の初月 3・最終月 2 と一致）。

計算例 2: `total = 120,000`、`months = 36` → `base = 3,333`、`remainder = 12`。index 1, 4, 7, …, 34（12 回）が 3,334、残り 24 回が 3,333、合計 120,000。初月 3,333、最終月 3,333。

計算例 3: `total = 12,001`、`months = 12` → index 5 だけ 1,001、他は 1,000。

## 8. 支払予定の生成 `FinanceRules.generatePayments`

関連 spec: [recorded-payment-corrections](../../openspec/specs/recorded-payment-corrections/spec.md)（支払日の変更と記録済みの期間）。定義: `FinanceRules.swift`（`FinanceRules.generatePayments`）。

`generatePayments(_ original: FinanceState, through end: Date) throws -> FinanceState` は、契約から未来の支払予定を作り、未確定の予定を契約に合わせて更新する。同じ入力で再実行しても結果は変わらず、既存の `id` を保つ。

```
indices = payments の key → 位置
for contract in contracts:
    if contract.totalPayment != nil: continue          // 計画は登録時に全回を作る。再生成しない
    for index in 0..<10_000:
        if let max = maximumCycles, index >= max: break
        due = interval.date(from: firstDueDate, index: index)      // 失敗は throw
        if due >= end: break
        if let endDate, due > endDate: break
        coverage = interval.date(from: startDate, index: index)    // 失敗は throw
        if let generationStart, due < generationStart: continue
        key = seriesId.uuidString + ":" + String(index)
        expected = (maximumCycles == index + 1) ? (finalAmount ?? expectedAmount) : expectedAmount
        if 既存の key がある:
            if 既存.status == .pending && !既存.isOverridden:
                既存.dueDate = due; 既存.coverageStart = coverage; 既存.expectedAmount = expected
        else if contract.status != .ended:
            追加 ScheduledPayment(id: UUID(), contractId, seriesId, cycleIndex: index,
                                  dueDate: due, coverageStart: coverage, expectedAmount: expected,
                                  legacyDatasetId: contract.legacyDatasetId)   // status .pending
            if payments.count > 10_000: throw FinanceError.invalid
```

| 規則 | 内容 |
| --- | --- |
| 系列 | キーは `seriesId:cycleIndex`（`cycleIndex` は 0 始まり）。周期・初回支払日・開始日を変えると `seriesId` が替わり、新しい系列として 0 回目から数え直す（`FinanceUseCases.saveContract`）。旧系列の未確定予定は変更適用日以後を `cancelled` にする |
| `generationStart` | これより前の支払日を作らない。系列を替えたとき `max(変更適用日, 最後に記録・スキップした回の次の期間の開始)` を入れる（`FinanceUseCases.periodAfterLastProcessed`: 月・年単位は次の支払日の月初、日・週単位は次の支払日） |
| `isOverridden` | 利用者が予定額・日付を変えた予定は更新しない |
| 処理済みの予定 | `recorded`・`skipped`・`cancelled` の行はキーを占有したまま更新しない。同じキーの行を作り直さない |
| 終了した契約 | 新しい行を作らない。既存の未確定・非上書きの行は更新対象のまま（終了時の取消は `saveContract` が行う） |
| `cancellationPlanned` | `active` と同じに生成する |
| 上限 | 契約ごとに `index` は最大 9,999。全契約合計で 10,000 行を超えたら `FinanceError.invalid` |
| 新規行の `updatedAt` | `Date()`。更新した既存行の `updatedAt` は変えない |

`end`（生成の終端、この日時より前の支払日まで作る）:

| 呼び出し元 | `end` |
| --- | --- |
| 画面の再読込 `KakeiboViewModel.refresh` | `Month(date: max(選択中の月の start, 今月の start)).shifted(13).start` |
| 契約の保存 `FinanceUseCases.saveContract` | `Month(date: effectiveFrom).shifted(13).start` |
| UI テストのシナリオ | 今日から 3 か月（`PersonalKakeibo/Infrastructure/UITestScenario.swift`） |

例: 今日が 2026-12-03 で 12 月を表示中 → `end` = 2028-01-01 0:00 JST。2026 年 12 月〜2027 年 12 月の 13 か月分の支払日まで作る。

例（月末と最終回）: 毎月、`startDate` 2026-01-15、`firstDueDate` 2026-01-31、`maximumCycles` 3、`expectedAmount` 1,000、`finalAmount` 1,200 → 予定は (2026-01-31, 対象 2026-01-15, 1,000)、(2026-02-28, 2026-02-15, 1,000)、(2026-03-31, 2026-03-15, 1,200)。

## 9. 口座残高 `FinanceRules.accountBalance`

定義: `FinanceRules.swift`（`FinanceRules.accountBalance`）。

```
balance = account.openingBalance
        + Σ posting.amount  （posting.accountId == account.id
                             かつ account.openingDate <= posting.date <= asOf）
```

溢れは `FinanceError.overflow`。資産口座は残高、負債口座は未払残高（どちらも正が通常）。期首日より前の仕訳は数えない。カード精算はカードの残高が精算額以上のときだけ許す（`FinanceUseCases.settleCard`）。

## 10. 分割払いのスケジュール

関連 spec: [installment-payments](../../openspec/specs/installment-payments/spec.md)（支払予定の金額と端数）、[bonus-payments](../../openspec/specs/bonus-payments/spec.md)（ボーナス払いの支払予定の金額）。

### 10.1 `InstallmentSchedule`

定義: `PersonalKakeibo/Domain/InstallmentSchedule.swift`。`cycleRange = 1...1_200`。

`make(principal:total:cycles:)`:

1. `cycles ∈ 1...1200`、`principal >= 0`、`total >= principal`、`total >= cycles` でなければ `FinanceError.invalid`。
2. `base = total / cycles`（切り捨て）。第 1〜`cycles-1` 回は `base`、最終回は `total - base × (cycles - 1)`。
3. `split(principal:amounts:)` で内訳を出す。

`split(principal:amounts:)`:

1. `amounts.count ∈ 1...1200`、`principal >= 0`、全ての額が 1 以上でなければ `invalid`。
2. `total = Σ amounts`（溢れは `overflow`）。`total < principal` は `invalid`。
3. `interestTotal = total - principal`。累計 `paid` ごとに `cumulativeInterest = proportionalShare(interestTotal, paid, total)`。その回の利息 = `cumulativeInterest - 前回までの累計`、元本 = 額 − 利息。

`proportionalShare(of value, numerator, denominator) = floor((value × numerator + floor(denominator / 2)) / denominator)`。128 ビット中間値（`UInt64.multipliedFullWidth`・`dividingFullWidth`）で溢れずに計算する。`value >= 0`、`0 <= numerator <= denominator`、`denominator > 0` でなければ `invalid`、商が `Int64.max` を超えたら `overflow`。

保証: 額の合計 = `total`、元本の合計 = `principal`、利息の合計 = `total - principal`。各回 `0 <= 利息 <= 額`、元本 0 以上。

| 入力（元本・総額・回数） | 額 | 利息 | 元本 |
| --- | --- | --- | --- |
| 100,000・110,000・10 | 11,000 ×10 | 1,000 ×10 | 10,000 ×10 |
| 100,000・100,003・3 | 33,334, 33,334, 33,335 | 1, 1, 1 | 33,333, 33,333, 33,334 |
| 100,000・100,000・3（手数料なし） | 33,333, 33,333, 33,334 | 0 ×3 | 額と同じ |
| 1・20・5 | 4 ×5 | 4, 4, 3, 4, 4 | 0, 0, 1, 0, 0 |

最後の例の利息累計: `paid` 4/8/12/16/20 に対し `floor((19×paid + 10)/20)` = 4/8/11/15/19。

登録時の追加条件（ドメイン外）: 回数は 2...1,200、元本 1 以上（`FinanceUseCases.registerInstallment`）。支払日は `BillingInterval()`（毎月）で `firstDueDate` から `index` 0...回数−1。各予定の `coverageStart = dueDate`、`plannedPrincipal`・`plannedInterest` に内訳を入れ、契約の `expectedAmount` は第 1 回の額。

### 10.2 `BonusSchedule`

定義: `PersonalKakeibo/Domain/BonusSchedule.swift`。`months = 1...12`。

`bonusFlags(dueDates:bonusMonths:)`: 各支払日の東京暦の「月」が `bonusMonths` に含まれるか。

`amounts(total:dueDates:bonusMonths:bonusAmount:)`:

| 順 | 条件・計算 | エラー |
| --- | --- | --- |
| 1 | `count = dueDates.count ∈ 1...1200`、`bonusMonths` が空でない、全て 1...12、`bonusAmount >= 1` | `invalid` |
| 2 | `k` = ボーナス月の支払の数。`k >= 1` | `invalid` |
| 3 | `bonusTotal = bonusAmount × k` | 溢れは `overflow` |
| 4 | `total >= bonusTotal` | `invalid` |
| 5 | `monthlyTotal = total - bonusTotal`、`monthlyTotal >= count` | `invalid` |
| 6 | `base = monthlyTotal / count`（切り捨て）。各回 `base`、最終回に余り `monthlyTotal - base × count` を足し、ボーナス月の回に `bonusAmount` を足す | 加算の溢れは `overflow` |

`make(principal:total:dueDates:bonusMonths:bonusAmount:)` は `amounts` の結果を `InstallmentSchedule.split` に渡す（元本と利息は額に比例して配分）。

例 1: 元本 100,000、総額 110,000、2026-11-01 から毎月 12 回、ボーナス月 6・12、加算 20,000。`k = 2`、`monthlyTotal = 70,000`、`base = 5,833`、余り 4。

| 回 | 支払月 | 額 | 元本 | 利息 |
| --- | --- | --- | --- | --- |
| 1 | 2026-11 | 5,833 | 5,303 | 530 |
| 2 | 2026-12 | 25,833 | 23,484 | 2,349 |
| 3〜4 | 2027-01〜02 | 5,833 | 5,303 | 530 |
| 5 | 2027-03 | 5,833 | 5,302 | 531 |
| 6〜7 | 2027-04〜05 | 5,833 | 5,303 | 530 |
| 8 | 2027-06 | 25,833 | 23,484 | 2,349 |
| 9〜11 | 2027-07〜09 | 5,833 | 5,303 | 530 |
| 12 | 2027-10 | 5,837 | 5,306 | 531 |

例 2: 元本 70,000、総額 80,003、2026-11-01 から 8 回、ボーナス月 6、加算 10,000 → 最終回（2027-06）が余りとボーナスの両方を受け `[8,750 ×7, 18,753]`。

例 3: 2026-01-31 から毎月 → 2 回目は 2026-02-28。ボーナス月 2 なら 2 回目がボーナス回（月末に切り詰めても月は変わらない）。

（例は `Tests/PersonalKakeiboDomainTests/BonusScheduleTests.swift` の期待値。元本・利息の列は 10.1 の式で算出）

## 11. 分割払いの進捗と内訳の提案

関連 spec: [installment-payments](../../openspec/specs/installment-payments/spec.md)（支払確認での内訳、残り回数と残額の表示）。定義: `PersonalKakeibo/Domain/InstallmentPlan.swift`。

### 11.1 `FinanceState.installmentStatus(for contractId:) throws -> InstallmentStatus?`

契約が無い、`totalPayment == nil`、`principal == nil` のいずれかで nil。

| 値 | 式 |
| --- | --- |
| `paidCount` | この契約の `recorded` の支払の数 |
| `remainingCount` | この契約の `pending` の支払の数 |
| `remainingPayment` | `pending` の `expectedAmount` の合計 |
| `remainingPrincipal` | `principal − Σ(recorded の principalAmount ?? 0) − Σ(-installmentCancellation 仕訳の amount)` |

`skipped`・`cancelled` は数えない。加算の溢れは `FinanceError.overflow`。

### 11.2 `FinanceState.suggestedSplit(for:amount:) throws -> (principal, interest)?`

支払が `pending` でない、または契約が計画でない（`installmentStatus` が nil）なら nil。

```
planned   = payment.plannedPrincipal ?? 0
candidate = (remainingCount == 1) ? remainingPrincipal : min(planned, remainingPrincipal)
principal = max(0, min(candidate, amount))
interest  = amount − principal
```

例: 残り 2 回、予定元本 10,000、残元本 15,000、入力額 11,000 → (10,000, 1,000)。最後の 1 回で残元本 15,000、入力額 11,000 → (11,000, 0)。最後の回の記録で残元本が 0 にならないと保存できない（`FinanceUseCases.recordPayment`）。

## 12. ホームの固定的な支払い `FinanceRules.commitmentOverview`

関連 spec: [monthly-commitment-overview](../../openspec/specs/monthly-commitment-overview/spec.md)。定義: `PersonalKakeibo/Domain/CommitmentOverview.swift`（`FinanceRules.commitmentOverview`）。

入力: `contracts`、`pendingPayments`（呼び出し側が `status == .pending` に絞る: `PersonalKakeibo/Presentation/FinanceViewModel.swift`（`pendingPayments`））、`month`、`budget: Int64?`（その月の `Budget.amount`）。

| 値 | 計算 |
| --- | --- |
| `monthlyEstimate` | `status != .ended` かつ `kind` が `installment`・`loan` 以外の契約の `interval.monthlyEquivalent(expectedAmount)` を `Decimal` で合計し、`NSDecimalRound(_, _, 0, .plain)` で円に丸める。`Int64.max` 超または NaN は `FinanceError.overflow` |
| `installmentAndLoanDue` | `month.range` に `dueDate` が入る予定のうち、契約の `kind` が `installment`・`loan` のものの `expectedAmount` 合計（契約の状態は問わない） |
| `unconfirmedSubscriptionCount` / `Amount` | 同じく月内の予定のうち、契約の `kind == .subscription` かつ契約が `ended` でないものの件数と `expectedAmount` 合計 |
| `total` | `monthlyEstimate + installmentAndLoanDue` |
| `budgetPercent` | `budget > 0` のとき `Int((Double(total) / Double(budget) * 100).rounded())`、それ以外 nil |
| `exceedsBudget` | `budget > 0` のとき `total > budget`、それ以外 `false` |

契約が見つからない予定、`insurance`・`fixedCost` の予定は件数・額に入れない。加算の溢れは `FinanceError.overflow`。

例: 毎月 1,000 円のサブスク、毎年 12,000 円の保険、毎週 1,000 円の固定費 → 1000 + 1000 + 4348.125 = 6348.125 → `monthlyEstimate = 6,348`。当月の分割払い予定 5,000 円 → `total = 11,348`。予算 100,000 円 → `budgetPercent = 11`、`exceedsBudget = false`。

## 13. 実質家計 `FinanceRules.effectiveMonth`

関連 spec: [installment-payments](../../openspec/specs/installment-payments/spec.md)（登録時の記帳と集計への反映、実質家計簿への反映）、[bonus-payments](../../openspec/specs/bonus-payments/spec.md)（分割払いと同じ記帳と集計）。定義: `FinanceRules.swift`（`FinanceRules.effectiveMonth`、`assetAllocated`）。

`effectiveMonth(_ state: FinanceState, month: Month) throws -> EffectiveMonth` は、その月に「実質的に負担した額」を契約分と所有物分に分けて返す。元本は資産・負債の移動であり支出に数えない。

### 13.1 契約分 `contracts`

`status` が `pending` か `recorded` の支払予定ごと（`skipped`・`cancelled` は除外）。契約が見つからない予定は除外。`amount = actualAmount ?? expectedAmount`。

| 契約の条件（上から順に判定） | その月に計上する額 |
| --- | --- |
| 計画（`totalPayment != nil`） | `Month(dueDate) == month` なら利息だけ: `recorded` は `interestAmount ?? 0`、`pending` は `plannedInterest ?? 0`。他の月は 0 |
| `kind` が `loan` か `installment`（計画でない） | `Month(dueDate) == month` なら `interestAmount ?? 0`（未確定は通常 0）。他の月は 0 |
| `interval.coverageMonths` が非 nil（月・年単位） | `i = monthOffset(coverageStart, month.start)`。`0 <= i < coverageMonths` なら `allocatedYen(amount, months: coverageMonths, index: i)`、それ以外 0 |
| それ以外（日・週単位） | `Month(dueDate) == month` なら `amount`、それ以外 0 |

月・年単位の契約は、支払日ではなく対象期間の開始月から `coverageMonths` か月に按分する。例: 毎年 12,000 円、`coverageStart` 2026-04-10 → 2026 年 4 月〜2027 年 3 月に各 1,000 円。12,001 円なら 7 節の例 3 と同じく対象期間の 6 か月目（2026 年 9 月）が 1,001 円。記録済みで実額が違えば実額を按分する。

### 13.2 所有物分 `assets`

所有物ごとに `i = monthOffset(purchaseDate, month.start)`。`i < 0`（購入前の月）は 0。

`assetAllocated(asset, monthIndex)`:

```
result = 0
if monthIndex < usefulMonths:
    result = allocatedYen(purchasePrice − expectedResidual, months: usefulMonths, index: monthIndex)
for repair in この所有物の修理:
    start     = monthOffset(purchaseDate, repair.date)
    remaining = max(1, usefulMonths − start)
    k         = monthIndex − start
    if 0 <= k < remaining:
        result += allocatedYen(repair.amount, months: remaining, index: k)
```

売却の扱い（`saleDate` がある場合）。`s = monthOffset(purchaseDate, saleDate)`:

| 月 | 計上額 |
| --- | --- |
| `i < s` | `assetAllocated(asset, i)` |
| `i == s`（売却月） | `purchasePrice − (salePrice ?? 0) + Σ(date <= saleDate の修理の amount) − Σ_{p=0}^{s−1} assetAllocated(asset, p)` |
| `i > s` | 0 |

売却月に、購入から売却までの実際の負担（価格 − 売却額 + 修理）と、それまでに按分済みの額との差を一括で計上する。売却額が按分後の残りより大きければ負（利益）になる。売却しない所有物は `usefulMonths` を過ぎると 0 で、残価は計上しない。

例（`Tests/PersonalKakeiboDomainTests/FinanceRulesTests.swift`）: 120,000 円・72 か月・残価 0、2026-01-15 購入 → 最初の 12 か月の合計 20,000 円、72 か月の合計 120,000 円、2032 年 1 月は 0。

例（売却）: 120,000 円・12 か月・残価 0、2026 年 1 月購入（各月 10,000）、2026 年 4 月に 80,000 円で売却 → 1〜3 月各 10,000、4 月 = 120,000 − 80,000 − 30,000 = 10,000、5 月以降 0。100,000 円で売れば 4 月は −10,000。

例（修理）: 使用予定 12 か月、購入 3 か月後の月に修理 9,000 円 → `remaining = 9`、購入月から 3〜11 か月目に各 1,000 円を加える。

### 13.3 合計

`contracts`・`assets` の各加算と、最後の `contracts + assets` の溢れは `FinanceError.overflow`。修理日が購入月より前の場合も同じ式で計算する（`start` が負になり `remaining` が `usefulMonths` より大きくなる）。

## 14. 履歴の支払行 `FinanceRules.historyPayments`

関連 spec: [history-contract-payments](../../openspec/specs/history-contract-payments/spec.md)。定義: `PersonalKakeibo/Domain/HistoryPayments.swift`（`FinanceRules.historyPayments`）。

支払予定ごと（契約が見つからなければ除外）。`accountName` = 契約の `paymentAccountId` の口座名（無ければ nil）。

| `status` | 条件 | 行 |
| --- | --- | --- |
| `pending` | `Month(dueDate) == month` | `phase = .scheduled`、`date = dueDate`、`amount = expectedAmount`、`principal`・`interest` は nil |
| `recorded` | `isSettlementContract(contract)`、かつ精算日の月が `month`。精算日 = `eventId == settlementEventId` かつ `kind == .loanSettlement` の最初の仕訳の `date`、無ければ `dueDate` | `phase = .recorded`、`date = 精算日`、`amount = actualAmount ?? expectedAmount`、`principal = principalAmount`、`interest = interestAmount` |
| `recorded`（精算型でない契約） | — | 出さない（記録は取引として履歴に出る） |
| `skipped`・`cancelled` | — | 出さない |

並び順: `date` 昇順。同日は入力配列の順（安定ソート）。行はどの合計にも含めない。

## 15. 取引の結び付き `recordLink`・`isSettlementContract`

関連 spec: [recorded-payment-corrections](../../openspec/specs/recorded-payment-corrections/spec.md)（履歴での特別な記録の変更不可、特別な記録以外の履歴の編集）。定義: `PersonalKakeibo/Domain/RecordLink.swift`。

`isSettlementContract(contract) = contract.totalPayment != nil || kind == .installment || kind == .loan`。精算型は 1 件の取引ではなく元本と利息の精算を記録する。

`recordLink(of transactionId:payments:contracts:refunds:)` の判定順:

| 順 | 条件 | 結果 |
| --- | --- | --- |
| 1 | `originalTransactionId == transactionId` の返金がある | `.refunded` |
| 2 | `transactionId` を持つ支払予定が無い | `.none` |
| 3 | その支払予定の契約が見つからない | `.settlementPayment(payment)`（判断できないので固定） |
| 4 | 契約が精算型 | `.settlementPayment(payment)` |
| 5 | それ以外 | `.simplePayment(payment, contract)` |

支払予定は配列内で最初に一致したものを採る。`isLocked`（履歴で編集・削除できない）は `.settlementPayment`・`.refunded`。`.simplePayment` は取引・支払予定・仕訳を連動して編集できる。編集時に精算型・返金済みの取引は `FinanceError.linkedToPayment`・`FinanceError.refunded` で拒否する（`FinanceUseCases.updateManual` ほか。[06](06-use-cases.md)）。

## 16. 記録済み支払の取り消し `revertStatuses`・`revertRefusal`

関連 spec: [recorded-payment-corrections](../../openspec/specs/recorded-payment-corrections/spec.md)（記録済みの支払いの取り消し、分割払い・ローンの記録の取り消し、変更を受け付けない理由の表示）。定義: `PersonalKakeibo/Domain/PaymentRevert.swift`。

`revertStatuses(for contract)`: 計画（`totalPayment != nil`）は `[.pending]`、それ以外（計画でないローン・分割払いを含む）は `[.pending, .skipped]`。

`revertRefusal(of payment:to status:in state:) -> PaymentRevertRefusal?`（nil は取り消せる）の判定順:

| 順 | 条件 | 結果 |
| --- | --- | --- |
| 1 | `state.payments` に同じ `id` が無い、その `status != .recorded`、または契約が無い | `.notRecorded` |
| 2 | `status` が `revertStatuses(for: contract)` に無い | `.statusNotAllowed` |
| 3 | 現在の行の `transactionId` を元取引とする返金がある | `.refunded` |
| 4 | 契約が計画でない | nil（取り消せる） |
| 5 | この契約の支払に `cancelled` か `skipped` がある、または `eventId == contract.id` の `installmentCancellation` 仕訳がある | `.planChanged` |
| 6 | この契約の `recorded` の中で `cycleIndex` が最大の行が現在の行 | nil、それ以外 `.notLatest` |

判定には引数の `payment` ではなく `state` 内の現在の行を使う。取り消しの実行（取引・仕訳・精算の削除）は `BackupRepository.revertRecordedPayment` が同じ判定を通してから行う（`PersonalKakeibo/Infrastructure/Store.swift`）。

## 17. 所有物のコストの目安 `assetCostEstimate`

関連 spec: [installment-payments](../../openspec/specs/installment-payments/spec.md)（実質コストの目安の表示）。定義: `PersonalKakeibo/Domain/AssetCostEstimate.swift`（`FinanceRules.assetCostEstimate`）。

`assetCostEstimate(price:residual:usefulMonths:) -> AssetCostEstimate?`:

- `price >= 0`、`residual >= 0`、`residual <= price`、`usefulMonths ∈ 1...1200` でなければ nil。`allocatedYen` が失敗しても nil。
- `firstMonthly = allocatedYen(price − residual, months: usefulMonths, index: 0)`、`lastMonthly = allocatedYen(price − residual, months: usefulMonths, index: usefulMonths − 1)`、`months = usefulMonths`。

`effectiveMonth` の所有物の按分と同じ式なので、登録画面の目安と実質家計の値が一致する。

| 入力（価格・残価・月数） | 初月 | 最終月 |
| --- | --- | --- |
| 120,000・0・36 | 3,333 | 3,333 |
| 120,000・12,000・36 | 3,000 | 3,000 |
| 10・0・4 | 3 | 2 |
| 5,000・0・1 | 5,000 | 5,000 |
| 100・101・12 / 100・0・0 / 100・0・1,201 | nil | nil |

## 18. サブスクの簡易登録 `QuickSubscription`

関連 spec: [subscription-quick-registration](../../openspec/specs/subscription-quick-registration/spec.md)。定義: `PersonalKakeibo/Domain/QuickSubscription.swift`。

`makeContract(name:amount:cycle:nextDueDate:categoryId:id:)`:

1. `trimmed = name` の前後の空白・改行を除いたもの。空、または `amount < 1` なら `FinanceError.invalid`。
2. `due = startOfDay(nextDueDate)`（東京）。
3. 返す契約: `id`、`name = trimmed`、`kind = .subscription`、`categoryId`、`expectedAmount = amount`、`isVariable = false`、`interval = BillingInterval(count: 1, unit: cycle.unit)`（毎月か毎年）、`startDate = due`、`firstDueDate = due`、`status = .active`。他は `FinanceContract.init` の既定値（`automaticallyRecordPayment = nil`、`autoRenew = false`、口座・終了日なし）。

名前の 100 文字上限はここでは検査せず、保存時の `FinanceRules.validate`（V27）で検査する。支払口座・自動確定・終了日などの詳細は呼び出し側が後から設定する（`PersonalKakeibo/Presentation/SubscriptionQuickView.swift`）。

`defaultCategory(lastUsed:categories:)`:

1. 使えるカテゴリ = `type == .expense` かつ `!isArchived`。
2. `lastUsed` が使えるカテゴリに含まれればそれを返す。
3. それ以外は使えるカテゴリを `(sortOrder, name)` の昇順（`name` は `String` の `<`、ロケール非依存）で並べた先頭。無ければ nil。

## 19. 契約一覧の絞り込み `ContractFilter`

関連 spec: [registration-entry-points](../../openspec/specs/registration-entry-points/spec.md)（契約一覧の種類による絞り込み）。定義: `PersonalKakeibo/Domain/ContractFilter.swift`。

`includes(kind)`: `all` は常に真、`subscription` は `subscription`、`installmentAndLoan` は `installment`・`loan`、`insuranceAndOther` は `insurance`・`fixedCost`。`apply(to:)` は入力順を保つ `filter`。ホームのカードの各行は対応するフィルタで契約一覧を開く（`CommitmentCard`）。

## 20. 通知時刻・URL・ウィジェット入力

### 20.1 `ReminderSlot.validate(_:) -> Bool`

定義: `PersonalKakeibo/Domain/ReminderSlot.swift`。次を全て満たすと真。

1. `slots.count <= 3`。
2. `id` が一意。
3. 全ての枠で `id ∈ 0..<3`、`hour ∈ 0..<24`、`minute ∈ 0..<60`。
4. `isEnabled` の枠の `hour × 60 + minute` が重複しない（無効な枠は同時刻でも可）。

画面で偽なら `NotificationSettingsError.duplicateTime`（`KakeiboViewModel`）。保存はちょうど 3 件を要求する（`DevicePreferences`）。詳細は [08](08-widget-and-notifications.md)。

### 20.2 `QuickEntryRoute.matches(_:)`

[03](03-domain-model.md) の 7.5 節の条件を全て満たす URL だけを受け付ける。`personalkakeibo://quick-entry/` は受理、`personalkakeibo://quick-entry?x=1`・`personalkakeibo://quick-entry/a` は拒否。

### 20.3 `WidgetEntryState.append(_:)`・`beginNext(keepingAmount:)`

定義: `PersonalKakeibo/Domain/WidgetEntry.swift`。

`append(digits)`:

1. `digits` が `"0"`〜`"9"` か `"00"` でなければ `KakeiboError.invalidAmount`。
2. `next = (amount + digits)` から先頭の `0` を全て除いたもの。
3. `next` が空でなく `Int64(next)` が失敗（`Int64.max` 超）なら `KakeiboError.invalidAmount`（`amount` は変えない）。
4. `amount = next`。

空の状態で `0`・`00` を押しても空のまま。`beginNext(keepingAmount: false)`: `sessionID` を新規発行、`keepingAmount` が偽なら `amount = ""`、`mode = .keypad`、`page = 0`、`savedTransaction`・`savedPosting` を nil。`categoryID`・`accountID`・`cancelledSessionID` は保つ。

## 21. 未確定・コードから読めない事項

- 1.2 節の未検査の演算（`Planning.remaining` の減算など）が溢れたときの期待動作は、コードからは「停止」としか読めない。意図された仕様かどうかは不明。
- `generatePayments` は終了した契約の既存の未確定予定を引き続き更新する。`saveContract` で終了時に取り消すため通常は残らないが、終了済み契約の未確定予定がバックアップから復元された場合の扱いが意図どおりかは読めない。
- 修理日が購入月より前の所有物は `validate` を通り、13.3 節の式で按分される。この組合せを想定しているかは読めない。
- 計画でない `loan`・`installment` 契約の未確定予定は `effectiveMonth` で 0、`commitmentOverview` で全額を計上する。両者の意味の違いはコードの式どおりで、仕様上の意図はコードから確定できない。

## 関連

- [README.md](README.md)
- [01-system-overview.md](01-system-overview.md)
- [02-architecture.md](02-architecture.md)
- [03-domain-model.md](03-domain-model.md)
- [05-persistence-and-backup.md](05-persistence-and-backup.md)
- [06-use-cases.md](06-use-cases.md)
- [07-screens-and-navigation.md](07-screens-and-navigation.md)
- [08-widget-and-notifications.md](08-widget-and-notifications.md)
- [09-errors-and-messages.md](09-errors-and-messages.md)
- [10-build-test-ci-release.md](10-build-test-ci-release.md)
- [11-traceability.md](11-traceability.md)
