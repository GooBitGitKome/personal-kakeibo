# ユースケース（アプリケーション操作）

この文書の範囲: `PersonalKakeibo/Application/*.swift` の全公開操作と、それを呼び出す `KakeiboViewModel`（`PersonalKakeibo/Presentation/KakeiboViewModel.swift`, `PersonalKakeibo/Presentation/FinanceViewModel.swift`）の操作を定める。各操作のシグネチャ、事前条件、どのレコードがどう変わるか（取引、記帳の種別と符号、支払予定の状態、契約、所有物）、保存の単位、投げるエラーを示す。
保存の仕組み（`Store.apply` の検査など）は [05-persistence-and-backup.md](05-persistence-and-backup.md)、検証規則と計算式は [04-business-rules.md](04-business-rules.md)、型の定義は [03-domain-model.md](03-domain-model.md) を参照する。

---

## 1 共通の仕組み

### 1.1 `FinanceUseCases.apply` — 1 操作 = 1 回の保存

定義: `PersonalKakeibo/Application/FinanceUseCases.swift`（`FinanceUseCases.apply`）

```
original = repository.snapshot()        // 生スナップショット
next = original
change(&next)                           // 値型で変更（throw で中断、何も保存しない）
FinanceRules.validate(next.finance, categories: next.categories, transactions: next.transactions)
repository.apply(next, expecting: original)   // 1 回の保存
```

- `FinanceUseCases` の操作（`ensurePayments`・`revertRecordedPayment` を除く）はすべてこの形で、変更は 1 回の `Store.apply` で全部保存されるか、何も保存されない。
- `Store.apply` が追加で投げうるエラー: `StoreError.changed`（読み取り後に変更あり）、`BackupFormat.validate` のエラー、`StoreError.invalidData`（ID の消失）、`StoreError.conflict`（記録済み LifeCost 支払の変更）、`KakeiboError.categoryTypeMismatch`、ロック取得失敗の `StoreError.conflict`。以下の各操作の「エラー」欄では、これらを「共通」と書く。
- `apply` は取引・契約・支払予定などを削除できない（記帳 `postings` だけは削除できる）。削除が必要な操作は `Store.delete(id:)` と `Store.revertRecordedPayment` を直接使う。

### 1.2 楽観的同時実行制御

呼び出し側が表示した値を引数で渡し、保存直前の値と比べる操作がある。違えば `FinanceError.changed`（「データが変更されました。再読み込みしてください。」）。

| 操作 | 比較する値 |
| --- | --- |
| `editPayment` / `skipPayment` / `recordPayment` | 引数 `expected: ScheduledPayment` と保存値が `==`（全フィールド） |
| `cancelInstallment` / `prepayInstallment` / `changeInstallmentTerms` | `expectedPendingCount` と `expectedRemainingPrincipal` が `installmentStatus` の値と一致 |
| `KakeiboViewModel.record` | 表示中の `RecurringPlan` と保存値が `==`（違えば `StoreError.changed`） |
| すべての `apply` | スナップショット全体（`StoreError.changed`） |

### 1.3 記帳（`AccountPosting`）の符号規則

`AccountPosting.amount` は「正 = 資産口座の残高が増える、または負債口座の未払残高が増える」（`PersonalKakeibo/Domain/IntegratedFinance.swift`（`AccountPosting`））。口座の残高は `openingBalance + Σ amount`（`openingDate` 以上・基準日以下の記帳）（`FinanceRules.accountBalance`）。

| `AccountKind` | 区分 | `isLiability` | ラベル |
| --- | --- | --- | --- |
| `cash` | 資産 | false | 現金 |
| `bank` | 資産 | false | 銀行口座 |
| `creditCard` | 負債 | true | クレジットカード |
| `loan` | 負債 | true | 借入金 |

操作ごとの符号（金額 `A` は正の整数）:

| 操作 → 記帳種別 | `cash` / `bank` | `creditCard` | `loan` |
| --- | --- | --- | --- |
| 支出の記録（`recordManual` / `updateManual` / 支払記録 / Widget 保存）→ `.transaction` | `-A` | `+A` | 不可（`FinanceError.invalid`。Widget は選択肢から除外し `FinanceError.missing`） |
| 収入の記録（`recordManual` / `updateManual`）→ `.transaction` | `+A` | `-A` | `-A` |
| 返金（`refund`）→ `.refund` | `+A` | `-A` | `-A` |
| 振替（`transfer`）→ `.transfer` | 振替元 `-A`、振替先 `+A` | 不可 | 不可 |
| カード精算（`settleCard`）→ `.cardSettlement` | 引落口座 `-A` | カード `-A` | 不可 |
| 分割・ローン支払（`recordPayment`、`prepayInstallment`）→ `.loanSettlement` | 支払元 `-支払額` | 未払口座 `-元本`（元本 > 0 のときだけ） | 未払口座 `-元本` |
| 分割払い登録（`registerInstallment`）→ `.installmentPurchase` | — | 未払口座 `+元本` | 未払口座 `+元本` |
| 分割払い取消（`cancelInstallment`）→ `.installmentCancellation` | — | 未払口座 `-残元本`（> 0 のときだけ） | 同左 |

支出の符号は `FinanceUseCases.postingAmount(_:for:)`（`loan` なら `FinanceError.invalid`、`creditCard` なら `+A`、それ以外 `-A`）で決まる。

`eventId` の値:

| 記帳種別 | `eventId` |
| --- | --- |
| `.transaction` | 取引の `id` |
| `.refund` | `FinanceRefund.id` |
| `.transfer` / `.cardSettlement` | 操作ごとの新しい `UUID()`（2 行で共有） |
| `.loanSettlement` | 新しい `UUID()`。支払の `settlementEventId` に保存 |
| `.installmentPurchase` / `.installmentCancellation` | 契約の `id` |

### 1.4 操作が作る取引の `source`

| 操作 | `Transaction.source` |
| --- | --- |
| `recordManual`、`TransactionUseCases.create`、Widget 保存 | `.manual`（既定値） |
| `recordPayment` / `recordSubscriptions` / `prepayInstallment`（手数料） | `.lifecost` |
| `PlanningUseCases.record` | `.recurring` |

`.lifecost` は契約の支払から作った取引を表す（旧 LifeCost 連携の名残の値）。

---

## 2 画面側の調停（`KakeiboViewModel`）

定義: `PersonalKakeibo/Presentation/KakeiboViewModel.swift`（`KakeiboViewModel`）

### 2.1 `refresh()`

画面の全データを読み直す。初期化時、ローカル書き込みの後、`NSPersistentStoreRemoteChange` 受信時、`scenePhase == .active` 時、月の切り替え時に呼ぶ。順序:

1. 支払予定の生成: `horizon = max(month.start, Month().start)`（表示中の月と当月の遅い方の月初）、`FinanceUseCases.ensurePayments(through: Month(date: horizon).shifted(13).start)`。すなわち期日がその 13 か月後の月初より前の支払予定を作る。
2. サブスクの自動記録: `FinanceUseCases.recordAutomaticSubscriptions()`。失敗しても続行し、`error = "自動確定できませんでした：" + 説明` を設定する。
3. `store.displaySnapshot()`（論理重複を畳む）→ `duplicateWarning = store.hasLogicalDuplicates` → `BackupFormat.validate(snapshot)`。
4. 画面状態を置き換える。`transactions` は `occurredAt` 降順 → `createdAt` 降順 → `id.uuidString` 昇順。
5. 選択中の口座が存在しないかアーカイブ済みなら `selectedAccountId = nil`。既定ジャンルが不正なら `preferences.setDefault(nil, …)`。入力中のジャンルが選択肢になければ既定ジャンルを選ぶ。
6. 通知を再登録（`updateNotifications()`）。
7. `summary = MonthlySummary.calculate(transactions, in: month.range, refunds:)`、`effective = FinanceRules.effectiveMonth(finance, month:)`。
8. `hasLoadedSnapshot = true`、`SharedStore.reloadWidgets()`。

1・3・7 のいずれかが失敗すると `summary = nil`、`effective = nil`、`error` にメッセージを設定する。

### 2.2 `perform(_:)`

`do { try operation(); refresh() } catch { error = error.localizedDescription }`。多くの画面操作はこれで包むか、`try` 後に自分で `refresh()` を呼ぶ。

---

## 3 `FinanceUseCases`

定義: `PersonalKakeibo/Application/FinanceUseCases.swift`, `PersonalKakeibo/Application/RecordedPaymentUseCases.swift`。初期化は `FinanceUseCases(repository: any BackupRepository)`。全メソッド `@MainActor`。

### 3.1 `ensurePayments(through end: Date) throws`

| 項目 | 内容 |
| --- | --- |
| 処理 | `FinanceRules.generatePayments(original.finance, through: end)` の結果が元と同じなら何もしない。違えば `FinanceRules.validate` → `repository.apply(next, expecting: original)` |
| 生成規則 | 分割計画（`totalPayment != nil`）は対象外。他の契約は `index` 0 から: `maximumCycles` に達したら終了、`due = interval.date(from: firstDueDate, index:)` が `end` 以上で終了、`endDate` より後で終了、`generationStart` より前は飛ばす。キー `"<seriesId>:<index>"` が既存なら、`pending` かつ `isOverridden == false` のときだけ `dueDate`・`coverageStart`・`expectedAmount` を更新。なければ契約が `ended` でない場合に `pending` の新規支払を追加（最終回は `finalAmount ?? expectedAmount`、`legacyDatasetId` を写す）。支払総数が 10,000 を超えると `FinanceError.invalid`。詳細 [04-business-rules.md](04-business-rules.md) |
| 変更 | `finance.payments` の追加・更新のみ |
| 保存 | 0 回または 1 回 |
| エラー | `FinanceError.invalid` / `.overflow`、共通 |

### 3.2 `saveAccount(_ account: FinanceAccount) throws`

| 項目 | 内容 |
| --- | --- |
| 変更 | 同じ `id` の口座を削除し、末尾に追加（新規・更新とも） |
| 検証 | `FinanceRules.validate`（名前 1〜100 文字、`openingBalance >= 0`、日付範囲、分割計画が参照する口座の種別など） |
| エラー | `FinanceError.invalid` / `.duplicate`、共通 |
| 画面側 | `KakeiboViewModel.saveAccount` は保存後 `refresh()`。`selectedAccountId == nil` かつ口座が負債でなければ、その口座を記録用の既定口座に選ぶ |

### 3.3 `saveContract(_ input: FinanceContract, effectiveFrom: Date = Date()) throws`

本体は `static saveContract(_:effectiveFrom:in:)`（他の操作から同じ保存の中で呼ぶ）。

| 段階 | 処理 |
| --- | --- |
| 分割計画の保護 | 既存または入力に `totalPayment` がある場合: 既存が存在し `totalPayment != nil` であること、かつ入力が既存と `name`・`memo`・`categoryId`・`necessity`・`usageFrequency`・`updatedAt` 以外で等しいこと。違えば `FinanceError.invalid`（新規の分割計画は `registerInstallment` でのみ作る） |
| 周期変更の判定 | 既存があり `interval`・`firstDueDate`・`startDate` のいずれかが違う → 周期変更 |
| 周期変更あり | `seriesId = UUID()`（新しい系列）。`generationStart = max(effectiveFrom, periodAfterLastProcessed(old) ?? effectiveFrom)`。この契約の `pending` かつ `dueDate >= effectiveFrom` の支払を `cancelled`（`updatedAt = Date()`） |
| 周期変更なし | `seriesId = 既存.seriesId`（入力値は無視） |
| 保存 | 同じ `id` の契約を削除して末尾に追加 |
| 繰り返し計画の置き換え | `replacedRecurringPlanId` が既存の `RecurringPlan` を指せば、その計画を `isEnabled = false`、`updatedAt = Date()` |
| 終了契約 | `status == .ended` なら、この契約の `pending` の支払をすべて `cancelled`（`updatedAt` は変えない） |
| それ以外 | `FinanceRules.generatePayments(through: Month(date: effectiveFrom).shifted(13).start)` |

- `periodAfterLastProcessed`: この契約の `recorded` または `skipped` の支払のうち `dueDate` 最大のものの次回期日を求め、`month`/`year` 単位ならその月の月初、`day`/`week` 単位ならその日の 0 時。該当なしは `nil`。前の期日で精算済みの期間に、新しい系列が二重に請求しないためである。
- 周期変更後も `effectiveFrom` より前の `pending` 支払は旧 `seriesId` のまま残る。`FinanceRules.validate` は `pending` の支払が契約の現 `seriesId` を持つことを要求するため、期日超過の未処理支払がある状態で周期を変えると `FinanceError.invalid` になる（コードから導かれる挙動）。
- エラー: `FinanceError.invalid` / `.overflow` / `.duplicate`、共通。
- 画面側: `KakeiboViewModel.saveContract` は保存後に `preferences.setLastContractCategory(contract.categoryId)`、`refresh()`、`requestNotifications()`。呼び出し元はクイック登録（`SubscriptionQuickView`、`QuickSubscription.makeContract` で `kind = .subscription`、`isVariable = false`、`interval = 1 か月 / 1 年`、`startDate = firstDueDate = 次回期日の 0 時`）と契約編集（`FinanceContractsView`）。どちらもサブスク以外または変動額なら `automaticallyRecordPayment = false` にする。

### 3.4 `saveAsset(_ asset: OwnedAsset) throws` / `saveRepair(_ repair: AssetRepair) throws`

| 項目 | 内容 |
| --- | --- |
| 変更 | 同じ `id` の所有物（修理）を削除して末尾に追加 |
| 検証 | `FinanceRules.validate`（名前 1〜100 文字、`expectedResidual <= purchasePrice`、`usefulMonths` 1〜1,200、売却日と売却額は両方あるか両方ないか、修理は存在する所有物を指し `amount > 0` など） |
| 記帳・取引 | 作らない |
| エラー | `FinanceError.invalid`、共通 |

### 3.5 `editPayment(_ expected: ScheduledPayment, amount: Int64, dueDate: Date) throws`

| 項目 | 内容 |
| --- | --- |
| 事前条件 | 保存値が `expected` と等しい、`expected.status == .pending`、`amount > 0`。違えば `FinanceError.changed` |
| 変更 | 支払の `expectedAmount = amount`、`dueDate = dueDate`、`isOverridden = true`（以後 `generatePayments` が上書きしない）、`updatedAt = Date()` |
| 注意 | 分割計画の支払は `plannedPrincipal + plannedInterest == expectedAmount` が必要なため、金額を変えると `FinanceError.invalid` になる（`FinanceRules.validate`） |
| エラー | `FinanceError.changed` / `.invalid`、共通 |

### 3.6 `skipPayment(_ expected: ScheduledPayment) throws`

| 項目 | 内容 |
| --- | --- |
| 事前条件 | 保存値が `expected` と等しく `pending`（違えば `FinanceError.changed`）。契約が分割計画（`totalPayment != nil`）なら `FinanceError.invalid`（元本が残るため。取消か条件変更を使う） |
| 変更 | `status = .skipped`、`updatedAt = Date()` |
| 取引・記帳 | 作らない |

### 3.7 `recordPayment(_ expected: ScheduledPayment, amount: Int64, categoryId: UUID, date: Date, accountId: UUID?, principal: Int64? = nil, memo: String = "") throws`

支払予定を実績として記録する。本体 `static recordPayment(..., in:)` は `recordSubscriptions` からも使う。

共通の事前条件（違えば `FinanceError.changed`）: 保存値が `expected` と等しい、`pending`、契約が存在、`amount > 0`、`memo.count <= 1000`。
`accountId` が指定され、その口座が存在しないかアーカイブ済みなら `FinanceError.missing`。

共通の変更: 支払の `actualAmount = amount`、`status = .recorded`、`updatedAt = Date()`。

**(a) 契約 `kind` が `.loan` または `.installment`（精算型）**

| 項目 | 内容 |
| --- | --- |
| 追加条件（違えば `FinanceError.invalid`） | 口座が指定され `bank` か `cash`。契約の `liabilityAccountId` が存在し負債口座。`principal` が指定され `0 <= principal <= amount` |
| 記帳 | `eventId = UUID()`。支払元口座に `.loanSettlement` `-amount`。`principal > 0` なら未払口座に `.loanSettlement` `-principal` |
| 支払 | `settlementEventId = eventId`、`principalAmount = principal`、`interestAmount = amount - principal` |
| 取引 | 利息 `> 0` のときだけ支出取引（`amount = 利息`、`categoryId`、`occurredAt = date`、`memo`、`source = .lifecost`）を追加し、支払の `transactionId` に設定。`AmountValidator.validate` を通す。元本は支出にしない |

**(b) それ以外（サブスク・保険・固定費）**

| 項目 | 内容 |
| --- | --- |
| 取引 | 支出取引（`amount`、`categoryId`、`occurredAt = date`、`memo`、`source = .lifecost`）を追加。`AmountValidator.validate`。支払の `transactionId` に設定 |
| 記帳 | 口座指定時のみ、`.transaction`（`eventId = 取引 id`、`date`、金額は §1.3 の支出の符号）。`loan` 口座は `FinanceError.invalid` |

**分割計画の完了**: 契約が `totalPayment != nil` で、記録後の `installmentStatus.remainingCount == 0` なら、`remainingPrincipal == 0` を要求し（違えば `FinanceError.invalid`）、契約を `status = .ended`、`updatedAt = Date()` にする。

エラー: `FinanceError.changed` / `.missing` / `.invalid`、`KakeiboError.missingCategory` / `.categoryTypeMismatch` / `.archivedCategory` / `.invalidAmount`、共通。
画面側: 支払確認シート（`FinanceHubView`）は、分割・ローンのとき入力した元本を、それ以外は `nil` を渡す。分割計画の元本初期値は `FinanceState.suggestedSplit`（計画元本を残元本で頭打ち、最終回は残元本全額、`0...amount` に収める）。

### 3.8 `recordSubscriptions(_ payments: [ScheduledPayment], month: Month) throws`

| 項目 | 内容 |
| --- | --- |
| 空配列 | 何もしない（保存なし） |
| 事前条件 | `payments` の `id` 重複で `FinanceError.duplicate`。各支払: `dueDate` が `month.range` 内、契約が存在し `kind == .subscription` かつ `status != .ended`。違えば `FinanceError.changed` |
| 処理 | 各支払に `recordPayment(payment, amount: payment.expectedAmount, categoryId: contract.categoryId, date: payment.dueDate, accountId: contract.paymentAccountId, memo: contract.name)` を順に適用（§3.7(b)） |
| 保存 | 全件で 1 回の `apply`。1 件でも失敗すれば何も保存しない |
| 画面側 | `KakeiboViewModel.recordSubscriptions(_:)` は `month: Month()`（当月）で呼び、`refresh()`・`requestNotifications()`。対象一覧 `currentMonthSubscriptions` は `ended` でないサブスク契約の `pending` 支払のうち期日が当月のもの |

### 3.9 `recordAutomaticSubscriptions(now: Date = Date()) throws`

| 項目 | 内容 |
| --- | --- |
| 対象契約 | `kind == .subscription`、`automaticallyRecordPayment == true`、`isVariable == false`、`status != .ended` |
| 対象支払 | 対象契約の `pending` 支払で、`dueDate` が `Month(date: now)` の範囲内かつ `dueDate <= now` |
| 処理 | `recordSubscriptions(対象支払, month: Month(date: now))`（1 回の保存、対象なしなら保存なし） |
| 注意 | 前月以前の未処理支払は自動記録しない。1 件でも失敗すると全件記録されない（例: 契約の `paymentAccountId` がアーカイブ済み → `FinanceError.missing`） |
| 呼び出し | `refresh()` のたび（§2.1） |

### 3.10 `recordManual(_ transaction: Transaction, accountId: UUID?) throws`

| 項目 | 内容 |
| --- | --- |
| 事前条件 | 同じ `id` の取引がない（あれば `FinanceError.duplicate`）。`AmountValidator.validate`（前値なし: アーカイブ済みカテゴリは `KakeiboError.archivedCategory`） |
| 取引 | そのまま追加（`isSavingsEligible` を含む） |
| 記帳 | `accountId` 指定時: 口座が存在しアーカイブされていないこと（違えば `FinanceError.missing`）。`.transaction`（`eventId = 取引 id`、`date = occurredAt`、金額は §1.3） |
| 保存 | 1 回の `apply` |

画面側 `KakeiboViewModel.save()`:

1. 二重実行防止（`isSaving`）。
2. `categoryId` なしは `KakeiboError.missingCategory`、`memo.count > 1000` は `StoreError.invalidData`。
3. `Transaction(type:, amount: AmountValidator.parse(amount), categoryId:, occurredAt: date, memo:, isSavingsEligible:)` を作り `recordManual(value, accountId: selectedAccountId)`。
4. 成功時: 金額・メモ・貯蓄フラグを空に戻し、既定ジャンルを選び直し、`refresh()`。メッセージ「保存しました（端末保存）」+ 予算残額文（`remainingText`）。
5. 金額入力 `appendAmount` は数字のみ、合計 19 桁まで。

### 3.11 `updateManual(_ transaction: Transaction, accountId: UUID?) throws`

| 項目 | 内容 |
| --- | --- |
| 事前条件 | 同じ `id` の取引が存在（なければ `FinanceError.missing`）。`FinanceRules.recordLink` が `.settlementPayment` なら `FinanceError.linkedToPayment`、`.refunded` なら `FinanceError.refunded`。`AmountValidator.validate`（前値付き: 同じカテゴリ・区分のままならアーカイブ済みでも可） |
| 取引 | 置き換え |
| 支払 | 結びつきが `.simplePayment(payment, _)` なら、その支払の `actualAmount = transaction.amount`、`updatedAt = Date()`。契約と後続の支払は変えない |
| 記帳 | `eventId == 取引 id` の `.transaction` 記帳をすべて削除し、`accountId` 指定時は §1.3 の符号で作り直す（口座不正は `FinanceError.missing`） |
| 保存 | 1 回の `apply` |

画面側 `KakeiboViewModel.update(_:amount:category:date:memo:isSavingsEligible:)`: `memo` 1,000 文字超は `StoreError.invalidData`。金額を `AmountValidator.parse`、`updatedAt = Date()`。`accountId` には既存の `.transaction` 記帳の口座を渡す（履歴編集では口座を変えない）。保存後 `refresh()`、メッセージ「更新しました」+ 残額文。

### 3.12 `transfer(amount: Int64, from sourceId: UUID, to destinationId: UUID, date: Date) throws`

| 項目 | 内容 |
| --- | --- |
| 事前条件（違えば `FinanceError.invalid`） | `amount > 0`、`sourceId != destinationId`、両口座が存在しアーカイブされていない、両方とも負債でない |
| 記帳 | `eventId = UUID()`。振替元 `.transfer` `-amount`、振替先 `.transfer` `+amount` |
| 取引 | 作らない（収支に含めない） |

### 3.13 `settleCard(amount: Int64, cardId: UUID, bankId: UUID, date: Date) throws`

| 項目 | 内容 |
| --- | --- |
| 事前条件（違えば `FinanceError.invalid`） | `amount > 0`、`cardId != bankId`、`cardId` が `creditCard`、`bankId` が `bank` か `cash`、`accountBalance(card, asOf: date) >= amount`。アーカイブ状態は検査しない |
| 記帳 | `eventId = UUID()`。引落口座 `.cardSettlement` `-amount`、カード `.cardSettlement` `-amount` |
| 取引 | 作らない（支出はカード利用時に計上済み） |

### 3.14 `refund(originalTransactionId: UUID, amount: Int64, date: Date, accountId: UUID?, memo: String = "") throws`

| 項目 | 内容 |
| --- | --- |
| 事前条件（違えば `FinanceError.invalid`） | `amount > 0`、`memo.count <= 1000`、元取引が存在し支出、`amount <= 元取引.amount`、既存返金の合計 + `amount` <= 元取引の金額（加算オーバーフローは `FinanceError.overflow`） |
| 返金 | `FinanceRefund(originalTransactionId:, date:, amount:, accountId:, memo:)` を追加 |
| 記帳 | `accountId` 指定時: 口座が存在しアーカイブされていないこと（違えば `FinanceError.missing`）。`.refund`（`eventId = refund.id`、負債口座 `-amount`、資産口座 `+amount`） |
| 取引 | 作らない。月次集計で支出から差し引く（`MonthlySummary.calculate`） |
| 影響 | 元取引は以後 `updateManual`・`delete`・支払の修正・取消ができない（`FinanceError.refunded` / `PaymentRevertRefusal.refunded`） |

### 3.15 `registerInstallment(_ input: InstallmentInput) throws -> UUID`（`@discardableResult`）

`InstallmentInput`: `name`, `categoryId`, `principal`, `totalPayment`, `cycles`, `purchaseDate`, `firstDueDate`, `paymentAccountId`, `liabilityAccountId`, `memo`（既定 `""`）, `asset: AssetInput?`（`category` 既定 `"その他"`, `usefulMonths`, `expectedResidual` 既定 0）, `bonus: BonusInput?`（`months: Set<Int>`, `amount`）。

| 項目 | 内容 |
| --- | --- |
| 事前条件（違えば `FinanceError.invalid`） | 前後空白除去後の名前が空でない、`principal >= 1`、`cycles` が 2〜1,200、`memo.count <= 1000`、支払元が存在・非アーカイブ・`bank` か `cash`、未払口座が存在・非アーカイブ・負債 |
| 日付 | `purchaseDate`・`firstDueDate` を東京時間の 0 時に丸める。期日は `BillingInterval()`（1 か月）で `firstDue` から `cycles` 回（月末日は丸める） |
| 回ごとの金額 | ボーナスなし: `InstallmentSchedule.make(principal:total:cycles:)`。ボーナスあり: `BonusSchedule.make(...)`、`bonusMonths = months` を昇順配列で保存。計算式は [04-business-rules.md](04-business-rules.md) |
| 所有物 | `asset` 指定時: `OwnedAsset(name, category, purchaseDate, purchasePrice: principal, expectedResidual, usefulMonths)` を追加し、契約の `financedAssetId` に設定 |
| 契約 | `FinanceContract(kind: .installment, categoryId, expectedAmount: 初回金額, startDate: purchaseDate, firstDueDate, paymentAccountId, liabilityAccountId, memo, financedAssetId, maximumCycles: cycles, principal, totalPayment, bonusMonths, bonusAmount)`。`interval` は既定の 1 か月 |
| 支払予定 | 全回を `pending` で作る: `cycleIndex` 0〜n-1、`dueDate = coverageStart = 期日`、`expectedAmount`、`plannedPrincipal`、`plannedInterest` |
| 記帳 | 未払口座に `.installmentPurchase` `+principal`（`eventId = 契約 id`、`date = purchaseDate`） |
| 取引 | 作らない（元本は支出にしない。利息は各回の記録時に支出） |
| 戻り値 | 新しい契約の `id` |
| 保存 | 1 回の `apply` |
| エラー | `FinanceError.invalid` / `.overflow`（スケジュール計算・検証）、共通 |

画面側は保存後 `refresh()`・`requestNotifications()`。要件は [installment-payments](../../openspec/specs/installment-payments/spec.md)、[bonus-payments](../../openspec/specs/bonus-payments/spec.md)。

### 3.16 分割計画の取消・繰上返済・条件変更（共通の前処理 `openPlan`）

| 検査 | エラー |
| --- | --- |
| 契約が存在し `installmentStatus` が取れる（分割計画である） | `FinanceError.missing` |
| `remainingCount == expectedPendingCount` かつ `remainingPrincipal == expectedRemainingPrincipal` | `FinanceError.changed` |
| `remainingCount > 0` かつ契約が `ended` でない | `FinanceError.invalid` |

`installmentStatus`: `paidCount` = `recorded` 件数、`remainingCount` = `pending` 件数、`remainingPayment` = `pending` の `expectedAmount` 合計、`remainingPrincipal` = `principal` − 記録済み `principalAmount` 合計 − `.installmentCancellation` で解放した額（`PersonalKakeibo/Domain/InstallmentPlan.swift`）。

#### `cancelInstallment(_ contractId: UUID, date: Date, expectedPendingCount: Int, expectedRemainingPrincipal: Int64) throws`

| 項目 | 内容 |
| --- | --- |
| 追加条件 | `liabilityAccountId` がある（なければ `FinanceError.invalid`） |
| 支払 | この契約の `pending` 支払をすべて `cancelled`（`updatedAt`）。記録済みは変えない |
| 記帳 | `remainingPrincipal > 0` なら未払口座に `.installmentCancellation` `-remainingPrincipal`（`eventId = 契約 id`、`date` は 0 時に丸める） |
| 契約 | `status = .ended`、`updatedAt` |
| 取引 | 作らない |

#### `prepayInstallment(_ contractId: UUID, date: Date, fee: Int64, memo: String = "", expectedPendingCount: Int, expectedRemainingPrincipal: Int64) throws`

| 項目 | 内容 |
| --- | --- |
| 追加条件（違えば `FinanceError.invalid`） | `fee >= 0`、`memo.count <= 1000`、`remainingPrincipal > 0`、`paymentAccountId` と `liabilityAccountId` がある |
| 金額 | `day` = `date` の 0 時。`total = remainingPrincipal + fee`（オーバーフローは `FinanceError.overflow`） |
| 支払 | 既存の `pending` をすべて `cancelled` にした後、新しい支払を追加: `cycleIndex` = 同じ系列の最大 `cycleIndex` + 1、`dueDate = coverageStart = day`、`expectedAmount = actualAmount = total`、`principalAmount = remainingPrincipal`、`interestAmount = fee`、`status = .recorded`、`settlementEventId = eventId` |
| 記帳 | `eventId = UUID()`。支払元 `.loanSettlement` `-total`、未払口座 `.loanSettlement` `-remainingPrincipal` |
| 取引 | `fee > 0` のときだけ支出取引（`amount = fee`、`categoryId = 契約のカテゴリ`、`occurredAt = day`、`memo` が空なら `契約名 + "（繰上返済手数料）"`、`source = .lifecost`）。支払の `transactionId` に設定 |
| 契約 | `status = .ended`、`updatedAt` |

画面側 `KakeiboViewModel.prepayInstallment` は `memo` を渡さない（常に既定の文言）。

#### `changeInstallmentTerms(_ contractId: UUID, remainingTotal: Int64, remainingCycles: Int, expectedPendingCount: Int, expectedRemainingPrincipal: Int64) throws`

| 項目 | 内容 |
| --- | --- |
| 追加条件 | ボーナス計画（`bonusAmount != nil`）は `FinanceError.invalid`（取消して再登録する）。`pending` 支払がない場合も `FinanceError.invalid` |
| スケジュール | `InstallmentSchedule.make(principal: remainingPrincipal, total: remainingTotal, cycles: remainingCycles)`（回数 1〜1,200、`remainingTotal >= remainingPrincipal`、`remainingTotal >= remainingCycles`。違えば `FinanceError.invalid`） |
| 支払 | 既存の `pending` をすべて `cancelled`。新しい系列で `cycleIndex` 0〜で追加。期日は最も早かった `pending` の `dueDate` から契約の `interval` で進める。`coverageStart = dueDate`、`plannedPrincipal`・`plannedInterest` を設定 |
| 契約 | `seriesId = UUID()`、`expectedAmount = 新スケジュール初回`、`maximumCycles = 記録済み件数 + remainingCycles`、`totalPayment = 記録済み支払額合計（actualAmount ?? expectedAmount）+ remainingTotal`、`updatedAt`。`principal` は変えない |
| 記帳・取引 | 作らない |

### 3.17 `correctRecordedPayment(paymentId: UUID, date: Date, amount: Int64, categoryId: UUID, memo: String) throws`

記録済みの支払を管理画面から書き換え、後続の支払に反映する。要件は [recorded-payment-corrections](../../openspec/specs/recorded-payment-corrections/spec.md)。

| 事前条件 | エラー |
| --- | --- |
| 支払が存在し `recorded`、契約が存在 | `FinanceError.changed` |
| `amount > 0`、`date` が対応範囲内、`memo.count <= 1000` | `FinanceError.invalid` |

`day` = `date` の東京時間 0 時。契約が精算型（`FinanceRules.isSettlementContract`: `totalPayment != nil` または `kind` が `installment` / `loan`）かで分岐する。

**(a) 精算型（`correctSettlement`）**

| 項目 | 内容 |
| --- | --- |
| 条件 | `amount == payment.actualAmount`（金額と元本・利息の内訳は変えられない。違えば `FinanceError.invalid`）。`settlementEventId` がある（なければ `FinanceError.invalid`） |
| 記帳 | `eventId == settlementEventId` の `.loanSettlement` 記帳すべての `date = day`（1 件もなければ `FinanceError.missing`） |
| 取引 | 利息取引があれば: 返金があると `FinanceError.refunded`。`occurredAt = day`、`categoryId`、`memo`、`updatedAt = Date()`、`AmountValidator.validate`（前値付き） |
| 支払 | 対象支払は `updatedAt` のみ更新（`dueDate` は変えない） |
| 後続（分割計画） | この契約の `pending` で `cycleIndex` が対象より大きい支払の `dueDate` を、同じ月の `day` の日（月が短ければ月末日）に移す。`updatedAt` 更新。`coverageStart` は変えない |
| 後続（計画なしローン） | 請求日変更（下記）があれば契約を再アンカーし、`saveContract(next, effectiveFrom: nextMonthStart)` |

**(b) それ以外（`correctSimple`）**

| 項目 | 内容 |
| --- | --- |
| 条件 | `transactionId` があり取引が存在（違えば `FinanceError.missing`）。返金があれば `FinanceError.refunded` |
| 取引 | `amount`、`occurredAt = day`、`categoryId`、`memo`、`updatedAt = Date()`。`AmountValidator.validate`（前値付き） |
| 記帳 | `eventId == 取引 id` の最初の `.transaction` 記帳があれば、`date = day`、`amount = postingAmount(amount, for: 口座)` |
| 支払 | `actualAmount = amount`、`updatedAt` |
| 契約 | `expectedAmount = amount`、`updatedAt = Date()`。請求日変更があれば再アンカー。`saveContract(next, effectiveFrom: nextMonthStart, in:)` を同じ保存の中で実行（§3.3）。日付が変わらなければ系列は同じで、`generatePayments` が `pending` かつ上書きされていない後続支払の `expectedAmount` を新額にする |

補助規則:

| 名前 | 規則 |
| --- | --- |
| 請求日変更 `billingDayChange` | 契約の `maximumCycles == nil` かつ `interval.unit` が `month` か `year`、かつ `day` の「日」が `firstDueDate` の「日」と違うとき、新しい日を返す。それ以外は `nil`（変更しない） |
| 再アンカー `reanchored` | 刻み `step = interval.count ×（year なら 12、month なら 1）`。`firstDueDate` の月初から `step × shift`（shift = 0〜60）か月後で、日数が新しい日以上の最初の月を探し、`firstDueDate` = その月の新しい日、`startDate` = 元の `startDate`（0 時）+ `step × shift` か月。見つからなければ `FinanceError.invalid` |
| `nextMonthStart` | `Month(date: max(payment.dueDate, 修正後の日付)).shifted(1).start`。記録済みの月に新系列の支払を作らないため |

保存は 1 回の `apply`。エラー: 上記、`KakeiboError.*`（カテゴリ検証）、共通。

### 3.18 `revertRecordedPayment(paymentId: UUID, to status: ScheduledPaymentStatus) throws`

`repository.revertRecordedPayment(id:to:)` に委ねる（`apply` は取引を削除できないため）。変更内容と順序は [05-persistence-and-backup.md](05-persistence-and-backup.md) §3.4。

| 拒否条件（`FinanceRules.revertRefusal`） | エラー（`PaymentRevertRefusal`） |
| --- | --- |
| 支払が `recorded` でない、または契約がない | `.notRecorded` |
| 戻し先が `revertStatuses(for: contract)` にない（分割計画は `[.pending]`、その他は `[.pending, .skipped]`） | `.statusNotAllowed` |
| 支払の取引に返金がある | `.refunded` |
| 分割計画で、`cancelled` か `skipped` の支払、または `.installmentCancellation` 記帳がある | `.planChanged` |
| 分割計画で、`cycleIndex` 最大の記録済み支払ではない | `.notLatest` |

変更の要約（1 回の保存）:

| 対象 | 変化 |
| --- | --- |
| 取引 | 支払の `transactionId` の取引行と貯蓄フラグを削除 |
| 記帳 | その取引の `.transaction` 記帳、`settlementEventId` の `.loanSettlement` 記帳を削除 |
| 支払 | `status = to`、`actualAmount`・`transactionId`・`principalAmount`・`interestAmount`・`settlementEventId` を `nil`、`updatedAt` |
| 契約 | 分割計画で `ended` なら `active`（`updatedAt`） |
| 所有物・修理 | その取引へのリンクを `nil` |

---

## 4 `TransactionUseCases`

定義: `PersonalKakeibo/Application/TransactionUseCases.swift`。初期化 `TransactionUseCases(transactions:categories:)`。保存は `TransactionRepository` / `CategoryRepository`（`Store`）を直接使い、記帳を扱わない。

| 操作 | 事前条件・処理 | 保存 | エラー |
| --- | --- | --- | --- |
| `create(type:amountText:categoryId:occurredAt:memo: = "", isSavingsEligible: = false, now: = Date()) -> Transaction`（`@discardableResult`） | `AmountValidator.parse(amountText)`、`memo` 1,000 文字以内、`createdAt = updatedAt = now`、`AmountValidator.validate`（前値なし） | `Store.save(_: Transaction)` 1 回 | `KakeiboError.invalidAmount` / `.invalidMemo` / `.missingCategory` / `.categoryTypeMismatch` / `.archivedCategory` / `.duplicateID` |
| `update(id:type:amountText:categoryId:occurredAt:memo:isSavingsEligible: = nil, now: = Date()) -> Transaction`（`@discardableResult`） | 既存取引が必要（なければ `KakeiboError.notFound`）。`memo` 検査、各値を置換、`isSavingsEligible` は非 `nil` のときだけ、`updatedAt = now`（`createdAt` は維持）、`AmountValidator.validate`（前値付き） | 同上 | 同上 + `.notFound` |
| `delete(id:)` | 呼び出し側が削除確認を取ってから呼ぶ | `Store.delete(id:)` 1 回（[05](05-persistence-and-backup.md) §3.4） | `FinanceError.refunded` / `.linkedToPayment`、`KakeiboError.duplicateID` |

- アプリ画面から使うのは `delete` だけ（`KakeiboViewModel.delete`）。新規・更新は口座記帳を伴う `FinanceUseCases.recordManual` / `updateManual` を使う。`create` / `update` はテスト（`Tests/PersistenceTests/PersistenceTests.swift`）から使われる。
- `KakeiboViewModel.delete(_ id:)`: 表示中の取引になければ何もしない。成功時メッセージ「削除しました」+ 残額文。

---

## 5 `SettingsUseCases`

定義: `PersonalKakeibo/Application/SettingsUseCases.swift`。初期化 `SettingsUseCases(categories:budgets:)`。

| 操作 | 処理 | 保存 | エラー |
| --- | --- | --- | --- |
| `addCategory(name:type:)` | 名前を前後空白除去し 1〜40 文字。`sortOrder` = 同じ区分の最大 `sortOrder` + 1（区分が空なら 0） | `Store.save(_: Category)` | `KakeiboError.invalidCategoryName` / `.overflow` / `.duplicateID` |
| `renameCategory(_:name:)` | 名前検証、`updatedAt = Date()` | 同上 | `.invalidCategoryName` / `.categoryTypeMismatch` / `.duplicateID` |
| `archive(id:archived:)` | `Store.setArchived`（`isArchived`、`updatedAt`） | 同上 | `.duplicateID`（対象 0 件を含む） |
| `reorder(ids:)` | `Store.reorder`: 配列の位置を `sortOrder` に、`updatedAt = Date()` | 1 回の `commit` | `.duplicateID` |
| `setBudget(month:amountText:)` | `AmountValidator.parse`。その月の予算があれば金額を更新、なければ `Budget(monthKey:)` を新規作成。`updatedAt = Date()` | `Store.save(_: Budget)` | `.invalidAmount` / `.invalidMonth` / `.duplicateID` |

画面側: `archiveCategory` は現在値を反転して渡す。並べ替えは区分ごとのセクション内の ID 配列を渡す（`CategoryView`）。カテゴリ・予算の画面操作は `perform` で包まれ、成功後に `refresh()`。

---

## 6 `PlanningUseCases`

定義: `PersonalKakeibo/Application/PlanningUseCases.swift`。初期化 `PlanningUseCases(planning:categories:)`。

### 6.1 `setBudget(previous: CategoryBudget?, categoryId: UUID, daily: String, monthly: String, reminds: Bool) throws`

| 項目 | 内容 |
| --- | --- |
| 事前条件 | カテゴリが存在し expense で非アーカイブ（違えば `KakeiboError.missingCategory`） |
| 値 | `previous ?? CategoryBudget(categoryId:)`。`daily` / `monthly` を前後空白除去し、空なら `nil`、それ以外は `AmountValidator.parse`。`reminds = reminds && (日額か月額がある)`。`updatedAt = Date()` |
| 保存 | `Store.save(_: CategoryBudget)`（差し替え後のスナップショットを `BackupFormat.validate`、計画行 upsert） |
| エラー | `.missingCategory` / `.invalidAmount`、`StoreError.conflict`（同カテゴリに別 ID の予算） |
| 画面側 | `KakeiboViewModel.setCategoryBudget` は `previous` に同カテゴリの既存予算を渡す。保存後 `refresh()`、`reminds` なら `requestNotifications()` |

### 6.2 `savePlan(_ plan: RecurringPlan) throws`

| 項目 | 内容 |
| --- | --- |
| 事前条件 | `memo` 1,000 文字以内（`KakeiboError.invalidMemo`）。`startDate` 対応範囲内（`KakeiboError.invalidMonth`）。`AmountValidator.validate`。無効な計画（`isEnabled == false`）は前値付きで検証し、アーカイブ済みカテゴリを保持できる。有効化するとアーカイブ済みカテゴリは `archivedCategory` |
| 保存 | `Store.save(_: RecurringPlan)`（`BackupFormat.validate` 後に upsert） |
| 画面側 | 保存後 `refresh()`。`reminds && isEnabled` なら `requestNotifications()` |

### 6.3 `deletePlan(id: UUID) throws`

`Store.deletePlan`: 計画行とその発生記録行を削除する。記録済みの取引は残る。対象がなくてもエラーにしない。画面側は `perform` で包み、メッセージ「繰り返し収支を削除しました」。

### 6.4 `record(_ due: DuePlan, amount: String, categoryId: UUID, date: Date, memo: String) throws`

| 項目 | 内容 |
| --- | --- |
| 値 | `memo` 1,000 文字以内（`invalidMemo`）。`Transaction(type: due.plan.type, amount: parse(amount), categoryId:, occurredAt: date, memo:, source: .recurring)`。`AmountValidator.validate`。`PlanOccurrence(planId:, dueDate: due.date（0 時に丸める）, status: .recorded, transactionId: 取引 id)` |
| 保存 | `Store.resolve(occurrence, transaction:)`: 取引行の挿入と発生記録の upsert を 1 回の `commit` |
| 記帳 | 作らない（口座を扱わない） |

`Store.resolve` の検査:

| 検査 | エラー |
| --- | --- |
| 同じ `key` の発生記録がない | `StoreError.conflict` |
| 計画が存在し有効 | `StoreError.changed` |
| `dueDate` が計画の何回目かに一致（週次は 7 日の倍数、月次は月差）し、`plan.date(at:) == dueDate`、かつ `dueDate <=` 今日の 0 時 | `StoreError.changed` |
| 取引あり: `status == .recorded`、`transaction.id == transactionId`、`source == .recurring`、`type == plan.type`、同 ID の取引が未登録 | `StoreError.invalidData` |
| 取引なし: `status == .skipped`、`transactionId == nil` | `StoreError.invalidData` |
| 取引のカテゴリ検証、追加後の `BackupFormat.validate` | `KakeiboError.*` ほか |

画面側 `KakeiboViewModel.record`: 表示中の計画と保存値が違えば `StoreError.changed`。成功後 `refresh()`、メッセージ「保存しました（端末保存）」+ 残額文。

### 6.5 `skip(_ due: DuePlan) throws`

`PlanOccurrence(status: .skipped)` を `Store.resolve(_, transaction: nil)` で保存する（検査は 6.4 と同じ）。取引は作らない。

---

## 7 `WidgetEntryUseCases`

定義: `PersonalKakeibo/Application/WidgetEntryUseCases.swift`

`perform(_ action: WidgetEntryAction, value: String = "", sessionID: UUID, deviceID: UUID, now: Date = Date()) throws` は `repository.performWidgetAction(...)`（`PersonalKakeibo/Infrastructure/WidgetEntryStore.swift`（`Store.performWidgetAction`））に委ねる。状態・取引・記帳を 1 回の保存で書く。

家計データを変える操作だけを示す（その他の操作は下書き状態だけを変える。詳細は [08-widget-and-notifications.md](08-widget-and-notifications.md)）。

| 操作 | 家計データの変化 | 主なエラー |
| --- | --- | --- |
| `.save` | 支出取引（`id = sessionID`、`amount = parse(state.amount)`、`categoryId`、`occurredAt = createdAt = updatedAt = now`、`source = .manual`）を挿入。口座選択時は `.transaction` 記帳（`creditCard` は `+A`、`cash`/`bank` は `-A`）。状態に `savedTransaction` / `savedPosting` を控え、`mode = .saved`。既に `saved` なら何もしない | `KakeiboError.missingCategory` / `.invalidAmount` / `.archivedCategory`、`FinanceError.missing`（口座）、`StoreError.conflict`（同 ID 取引あり） |
| `.undo` | `saved` の取引が控えと同一で、支払・返金・所有物・修理から参照されず、記帳が控えと一致する場合だけ、取引行・貯蓄フラグ・記帳を削除し、金額を残して次の入力へ | `StoreError.changed` / `.conflict` |

呼び出し元: Widget（`WidgetEntryRuntime.perform`、失敗は `widget-error.json` に保存）とアプリ内のクイック入力（`QuickExpenseViewModel.perform`、`save`/`undo` 成功後に `onCommit` で `refresh()`）。

---

## 8 画面操作の一覧（`KakeiboViewModel`）

`KakeiboViewModel.swift` と `FinanceViewModel.swift` の操作が呼ぶ UseCase と後処理。

| 画面操作 | 呼ぶもの | 後処理 |
| --- | --- | --- |
| `save()` | `FinanceUseCases.recordManual` | §3.10 |
| `update(_:amount:category:date:memo:isSavingsEligible:)` | `FinanceUseCases.updateManual` | `refresh()`、「更新しました」 |
| `delete(_:)` | `TransactionUseCases.delete` | `perform`、「削除しました」 |
| `setBudget(_:)` | `SettingsUseCases.setBudget(month: 表示中の月)` | 呼び出し側 |
| `addCategory` / `renameCategory` / `archiveCategory` / `reorderCategories` | `SettingsUseCases` | 呼び出し側（`perform`） |
| `exportData(csv:)` | `BackupFormat.csv` / `encode`（`store.snapshot()`） | [05](05-persistence-and-backup.md) §8.7 |
| `previewImport(_:overwrite:)` / `restore(_:)` | `BackupFormat.decode` / `preview`、`Store.apply` | [05](05-persistence-and-backup.md) §10 |
| `saveAccount` | `FinanceUseCases.saveAccount` | `refresh()`、既定口座の自動選択 |
| `saveContract` | `FinanceUseCases.saveContract` | 最後の契約カテゴリ保存、`refresh()`、通知 |
| `saveAsset` / `saveRepair` | `FinanceUseCases.saveAsset` / `saveRepair` | `refresh()` |
| `editPayment` / `skipPayment` / `recordPayment` | 同名 | `refresh()` |
| `recordSubscriptions(_:)` | `FinanceUseCases.recordSubscriptions(month: Month())` | `refresh()`、通知 |
| `correctRecordedPayment` / `revertRecordedPayment` | 同名 | `refresh()` |
| `transfer` / `settleCard` / `refund` | 同名 | `refresh()` |
| `registerInstallment` / `cancelInstallment` / `prepayInstallment` / `changeInstallmentTerms` | 同名 | `refresh()`、通知 |
| `setCategoryBudget` / `savePlan` / `deletePlan` / `record` / `skip` | `PlanningUseCases` | §6 |
| `setNotificationSlots(_:)` | `ReminderSlot.validate`（違反は `NotificationSettingsError.duplicateTime`）→ `DevicePreferences.setSlots` | 通知 |
| `setDefaultCategory(_:)` | `DevicePreferences.setDefault` | 「起動時の初期ジャンルを設定しました」 |
| `selectMonth(_:)` / `moveMonth(_:)` | — | 月を変えて `refresh()`（支払生成の範囲も変わる） |
| `completeWelcome()` | `DevicePreferences.completeWelcome` | — |

「通知」は `requestNotifications()`: 通知対象があり有効な時刻枠があれば権限を求めてから再登録し、なければ再登録だけを行う（[08-widget-and-notifications.md](08-widget-and-notifications.md)）。

---

## 未確定・コードから読めない事項

- `correctSettlement` のコメントは「支払も新しい日付へ移る」と述べるが、コードは対象支払の `dueDate` を変えず `updatedAt` だけを更新する。どちらが意図かはコードからは決められない。本書はコードの挙動を記載した。
- `saveContract` の `status == .ended` 分岐で `pending` を `cancelled` にする際、他の分岐と違い `updatedAt` を更新しない。意図的かは読めない。
- 周期変更時に `effectiveFrom` より前の `pending` 支払が残ると検証で `FinanceError.invalid` になる挙動（§3.3）が想定どおりかは読めない。
- `TransactionUseCases.create` / `update` を画面から使わない理由（口座記帳を伴わない旧経路として残っているか）はコードに記載がない。

## 関連

- [README.md](README.md)
- [01-system-overview.md](01-system-overview.md)
- [02-architecture.md](02-architecture.md)
- [03-domain-model.md](03-domain-model.md)
- [04-business-rules.md](04-business-rules.md)
- [05-persistence-and-backup.md](05-persistence-and-backup.md)
- [07-screens-and-navigation.md](07-screens-and-navigation.md)
- [08-widget-and-notifications.md](08-widget-and-notifications.md)
- [09-errors-and-messages.md](09-errors-and-messages.md)
- [10-build-test-ci-release.md](10-build-test-ci-release.md)
- [11-traceability.md](11-traceability.md)
