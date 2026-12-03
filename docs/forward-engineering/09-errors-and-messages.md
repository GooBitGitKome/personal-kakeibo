# 09 エラーとメッセージ

この文書の範囲：コードで定義するすべてのエラー型について、ケース、利用者に見える日本語文言、主な送出箇所、画面での出し方をまとめる。あわせて、画面固有の検証文言と、成功・状態を知らせる文言を一覧にする。
画面の構成は [07-screens-and-navigation.md](07-screens-and-navigation.md)、Widget と通知の状態文言の背景は [08-widget-and-notifications.md](08-widget-and-notifications.md)、検証規則そのものは [04-business-rules.md](04-business-rules.md) を参照する。
文言はコードの文字列をそのまま記す。全角・半角、句読点を変えない。

## 1. 表示経路

すべてのエラー型は `LocalizedError` で、画面には `error.localizedDescription`（= `errorDescription`）を出す。経路は次の6種類。

| 記号 | 経路 | 仕組み | 定義 |
|---|---|---|---|
| R | ルートアラート | `KakeiboViewModel.error` に文字列を入れる。`ContentView` のアラート、タイトル「操作できませんでした」、ボタン「閉じる」、本文はエラー文。`perform { }` は失敗時にこれを設定する | `ContentView.swift`（`ContentView`）、`KakeiboViewModel.swift`（`perform`） |
| I | フォーム内の赤字 | 画面ローカルの `@State error: String?` を `Text(error).foregroundStyle(.red)` で表示。シートは閉じずに入力を保つ | 各シート |
| S | シート内アラート | 画面ローカルの `error` を、そのシートに付けたアラートで表示。ルートアラートはシートの上に出ないため | `MonthlyBudgetEditor`、`ContractEditorView`、`AssetEditorView`、`SubscriptionQuickView` |
| F | 全面表示 | `ContentUnavailableView` とボタン「再試行」 | `PersonalKakeiboApp`、`QuickExpenseView` |
| W | Widget 内の赤字 | `widget-error.json` 経由で `WidgetEntrySnapshot.error` に載せる | `WidgetEntryRuntime`、`WidgetEntryPanel` |
| P | 入力の問題表示 | 保存前に計算した `problem` を赤字で表示し、保存ボタンを無効化 | `InstallmentRegisterView`、`InstallmentActionView`、`RecordCorrectionView` |

## 2. エラー型

### 2.1 KakeiboError

`PersonalKakeibo/Domain/Models.swift`（`KakeiboError`）。`Equatable`。

| ケース | 文言 | 主な送出箇所 |
|---|---|---|
| `invalidAmount` | 金額は1以上の整数で入力してください。 | `AmountValidator.parse`／`validate`、`MonthlySummary.calculate`（`Calculations.swift`）、`WidgetEntryState.append`、`BackupFormat.decode`／`validate`、`Store.save` |
| `missingCategory` | カテゴリが見つかりません。選び直してください。 | `AmountValidator.validate`、`PlanningUseCases.setBudget`、`BackupFormat.validate`、`Store.performWidgetAction`（`selectCategory`、`save`）、`KakeiboViewModel.save`（カテゴリ未選択）、`PlanEditor.save`、`RecordPlanView` |
| `categoryTypeMismatch` | 収支区分に合うカテゴリを選んでください。 | `AmountValidator.validate`、`BackupFormat.preview`、`Store.apply`／`save` |
| `archivedCategory` | アーカイブ済みのカテゴリは新規入力に使えません。 | `AmountValidator.validate` |
| `invalidCategoryName` | カテゴリ名は1〜40文字で入力してください。 | `SettingsUseCases.validatedName`（前後空白除去後 1〜40文字）、`BackupFormat.validate`、`Store.save` |
| `invalidMemo` | メモは1,000文字以内で入力してください。 | `TransactionUseCases.create`／`update`、`PlanningUseCases.savePlan`／`record` |
| `overflow` | 金額の合計が計算できる範囲を超えています。 | `MonthlySummary.calculate`、`checkedAdd`、`SettingsUseCases.addCategory`（`sortOrder` の溢れ） |
| `notFound` | 対象のデータが見つかりません。再読み込みしてください。 | `TransactionUseCases.update` |
| `duplicateID` | 同じIDのデータが複数あります。 | `Store` の各読み書き（`allTransactions`、`find`、`save`、`delete`、`apply`、`reorder`、`setArchived`、`snapshot`、`upsertPlanning`、`revertRecordedPayment` など）、`BackupFormat.validate`、`TransactionUseCases` |
| `invalidMonth` | 正しい年月を指定してください。 | `Month.init(key:)`、`Planning.remaining`、`PlanningUseCases.savePlan`（対応外の開始日） |

### 2.2 FinanceError

`PersonalKakeibo/Domain/IntegratedFinance.swift`（`FinanceError`）。`Equatable`。

| ケース | 文言 | 主な送出箇所 |
|---|---|---|
| `invalid` | 金額、日付、または関連するデータを確認してください。 | `FinanceRules.validate`／`validateInstallmentPlans`／`generatePayments`／`allocatedYen`、`InstallmentSchedule.make`／`split`／`proportionalShare`、`BonusSchedule.amounts`、`BillingInterval.date`／`monthlyEquivalent`、`QuickSubscription.makeContract`、`FinanceUseCases`（`transfer`、`settleCard`、`refund`、`recordPayment`、`skipPayment`、`saveContract`、`registerInstallment`、`cancelInstallment`、`prepayInstallment`、`changeInstallmentTerms` など）、`RecordedPaymentUseCases`、`Store.revertRecordedPayment`、`StoredModels.value`。画面側：`AccountEditorView`（残高が 0 以上の整数でない）、`ContractEditorView`（回数が 1...10000 外）、`AssetEditorView`（価格・残存・月数・売却価格）、`SubscriptionQuickView`（カテゴリ未選択） |
| `duplicate` | 同じデータが既に登録されています。 | `FinanceRules.validate`、`FinanceUseCases.recordManual`、`recordSubscriptions`（同じ予定の重複指定） |
| `missing` | 関連するデータが見つかりません。 | `FinanceUseCases`（`recordManual`、`updateManual`、`recordPayment`、`refund`、`endContract`、`changeInstallmentTerms` など）、`RecordedPaymentUseCases.correctSimple`／`correctSettlement`、`FinanceRules.validate`、`Store.revertRecordedPayment`、`Store.performWidgetAction`（口座が無効）。画面側：`AccountMoneyActionView`（口座未選択） |
| `changed` | データが変更されました。再読み込みしてください。 | `FinanceUseCases.editPayment`／`recordPayment`／`skipPayment`／`recordSubscriptions`（対象が当月のサブスクでない等）、分割払い操作の期待値（未払い回数・残り元本）不一致、`RecordedPaymentUseCases.correctRecordedPayment`、`Store.revertRecordedPayment` |
| `overflow` | 金額が計算できる範囲を超えています。 | `FinanceRules.add`／`cumulative`、`InstallmentSchedule`、`BonusSchedule`、`CommitmentOverview`、`BillingInterval.date` |
| `linkedToPayment` | この取引は、分割払い・ローンの支払いの記録です。管理の「支払予定」から変更してください。 | `FinanceUseCases.updateManual`、`Store.delete` |
| `refunded` | 返金の記録があるため、変更・削除できません。 | `FinanceUseCases.updateManual`、`RecordedPaymentUseCases.correctSimple`／`correctSettlement`、`Store.delete` |

### 2.3 StoreError

`PersonalKakeibo/Infrastructure/Store.swift`（`StoreError`）。

| ケース | 文言 | 主な送出箇所 |
|---|---|---|
| `invalidData` | データの形式または参照が不正です。 | `BackupFormat.decode`／`validate`、`Store.apply`／`save`／`resolve`／`decodePlanning`、`StoredModels.value`、`KakeiboViewModel.save`／`update`（メモが1,000文字超）、`KakeiboViewModel.previewImport`（ファイルサイズが取れない、または 50 MB 超） |
| `conflict` | 既存データと競合しています。内容を確認してください。 | `BackupFormat.merge`／`validate`、`Store.apply`／`resolve`／`upsertPlanning`、`SharedStoreLock.withLock`（ロックファイルを開けない、または3秒以内にロックを取れない）、`DevicePreferences.setSlots`（3枠でない・不正）、`Store.performWidgetAction`（同じ ID の取引が既にある、取り消し対象に関連レコードがある、行が複数） |
| `changed` | プレビュー後にデータが変わりました。再度プレビューしてください。 | `Store.apply`（`expecting` と現在値が不一致）、`Store.resolve`、`KakeiboViewModel.record`（繰り返し計画が変わった）、`Store.performWidgetAction`（`sessionID` 不一致、状態行なし、保存済み状態での不正操作、取り消し対象が変更済み） |
| `unsupported` | このバックアップのバージョンには対応していません。 | `BackupFormat.decode` |

`StoreError.changed` の文言は復元プレビュー向けだが、Widget の操作や繰り返し収支の記録でも同じ文言が出る。メモ超過も `KakeiboError.invalidMemo` でなく `StoreError.invalidData` の文言になる（`KakeiboViewModel.save`／`update` が先に検査するため）。

### 2.4 PaymentRevertRefusal

`PersonalKakeibo/Domain/PaymentRevert.swift`（`PaymentRevertRefusal`、`FinanceRules.revertRefusal`）。`Equatable`。

| ケース | 文言 | 判定（`revertRefusal(of:to:in:)` の順） |
|---|---|---|
| `notRecorded` | この支払いは、記録済みではありません。 | 予定が見つからない、`recorded` でない、または契約がない |
| `statusNotAllowed` | 分割払いの記録は、未確定に戻すことだけができます。 | 戻し先が `revertStatuses` にない（分割払いは `.pending` のみ） |
| `refunded` | 返金の記録があるため、取り消せません。 | 予定の取引に返金がある |
| `planChanged` | 条件の変更・繰上返済・取消をした分割払いの記録は、取り消せません。 | 分割払いで、同じ契約に `cancelled`／`skipped` の予定があるか、`installmentCancellation` のポスティングがある |
| `notLatest` | 分割払いの記録は、新しい回から順に取り消してください。 | 分割払いで、記録済みのうち `cycleIndex` が最大の回でない |

表示：`RecordCorrectionView` は事前に `revertRefusal(to: .pending)` を計算し、理由があれば「記録を取り消す」の代わりに理由文を caption で出す（識別子 `correction.revertRefusal`）。実行時は `Store.revertRecordedPayment` が同じ判定で `throw` し、履歴からの取り消しは R、訂正画面からは I に出る。

### 2.5 SharedStoreError

`PersonalKakeibo/Infrastructure/SharedStore.swift`（`SharedStoreError`）。

| ケース | 文言 | 送出箇所 | 表示 |
|---|---|---|---|
| `unavailable` | 共有保存領域を開けません。アプリの署名設定を確認してください。 | `SharedStore.directory()`（App Group のコンテナ URL が取れない） | アプリ起動：F。全画面入力：F。Widget：タイムラインのエラー文 |
| `needsPreparation` | 最初に家計簿アプリを一度開いて、Widgetの準備を完了してください。 | `SharedStore.open(isWidget: true)` で `ready.json` がない | Widget（タイムラインのエラー文、または操作時 W） |
| `inconsistent` | 共有データの準備を完了できませんでした。元のデータは保持しています。 | `SharedStore.open`：`ready.json` はあるがストアファイルがない／アプリ起動時に `cloudContainer` が記録値と違う／旧ストアからの移行で内容が一致しない、または移行先が空でない | アプリ起動：F |

### 2.6 IntegrationError

`LocalPackages/LifeCostIntegration/Sources/LifeCostIntegration/PaymentExport.swift`（`IntegrationError`）。`Equatable`。

| ケース | 文言 | 主な送出箇所 |
|---|---|---|
| `invalid` | 連携データの形式・金額・日付が不正です。 | `PaymentDates.parse`、`PaymentExport`／`PaymentExportCodec`、`LifeCostDomain`、`LifeCostValidation.validate`（`PersonalKakeibo/Domain/LifeCostPayments.swift`） |
| `unsupported` | このデータ形式には対応していません。アプリを更新してください。 | `PaymentExport`、`LifeCostDomain/Models.swift` |
| `duplicate` | 同じ予定のデータが重複しています。 | `LifeCostValidation.validate`、`PaymentExport`、`LifeCostDomain/Models.swift` |
| `tooLarge` | データの件数またはファイルサイズが上限を超えています。 | `PaymentExportCodec`、`LifeCostBackup`、`LifeCostEngine`、`LifeCostDomain/Models.swift` |
| `unavailable` | 連携が未設定、またはLifeCostの共有ファイルがありません。 | 現行コードに送出箇所なし |
| `changed` | データが変更されました。再度内容を確認してください。 | `LifeCostValidation.protectRestore`、`LifeCostBackup`、`LifeCostEngine` |
| `overflow` | 金額または改訂番号が計算可能な範囲を超えています。 | `PaymentExport` |

アプリから到達する経路は `BackupFormat.validate`（`refresh()`、CSV 出力、復元プレビュー）と `BackupFormat.preview` の `protectRestore` で、いずれも R に出る。LifeCost の読込は廃止済み（[legacy-import-retirement](../../openspec/specs/legacy-import-retirement/spec.md)）。

### 2.7 NotificationSettingsError

`PersonalKakeibo/Presentation/KakeiboViewModel.swift`（`NotificationSettingsError`）。

| ケース | 文言 | 送出箇所 | 表示 |
|---|---|---|---|
| `duplicateTime` | 通知は異なる時刻で、1日最大3回に設定してください。 | `KakeiboViewModel.setNotificationSlots`（`ReminderSlot.validate` が偽） | `NotificationSettingsView` の I |

### 2.8 UITestScenario.Failure

`PersonalKakeibo/Infrastructure/UITestScenario.swift`（`UITestScenario.Failure`）。起動引数 `-uiTestScenario <name>` のときだけ発生する。

| ケース | 文言 | 送出箇所 | 表示 |
|---|---|---|---|
| `defaultsUnavailable` | UIテスト用の設定領域を開けません。 | `UITestScenario.isolatedDefaults`（スイート `com.example.PersonalKakeibo.uitest` を作れない） | F（家計簿を開けません） |
| `unknown(name)` | `UIテストのシナリオ「<name>」は存在しません。使えるのは empty、accountsOnly、withContracts、withRecordedPayments です。` | `UITestScenario.makeStore(named:)` | F |

使えるシナリオ名は `UITestScenario.allCases` を「、」で連結したもの。

### 2.9 専用のエラー型がないもの

- `QuickSubscription` は独自の型を持たず、`FinanceError.invalid` を投げる（名前が空白のみ、または金額 < 1）。`SubscriptionQuickView` は保存前に名前を検査し、画面固有の文言を出す（§3）。
- 例外以外の失敗は文字列で直接扱う：`ReminderService.status`、`CloudAccount.description()`、`KakeiboViewModel.remainingText`、`refresh()` の自動確定失敗（§4）。

## 3. 画面固有の検証文言

型を介さず、画面が文字列を直接出すもの。

### 3.1 保存前の問題表示（P）

| 画面 | 条件 | 文言 |
|---|---|---|
| `RecordCorrectionView` | 単純型の支払いで金額が `AmountValidator.parse` 不可 | 金額は、1円以上の整数で入力してください。 |
| `InstallmentRegisterView` | 名前が空白のみ | 名前を入力してください。 |
| | 金額・回数が数値でない（手数料あり） | 購入額と支払総額は、1円以上の整数で入力してください。 |
| | 同（手数料なし） | 購入額は、1円以上の整数で入力してください。 |
| | 回数が 2...1200 外 | 回数は2回以上1,200回以下で入力してください。 |
| | 総額 < 購入額 | 支払総額は購入額以上である必要があります。 |
| | 総額 < 回数 | 支払総額は回数以上である必要があります。 |
| | ボーナス加算額が不正 | ボーナス月の加算額は、1円以上の整数で入力してください。 |
| | ボーナス月なし | ボーナス月を1つ以上選んでください。 |
| | 期間にボーナス月が含まれない | 支払期間にボーナス月が含まれません。 |
| | 加算額が大きすぎる | 加算額が大きすぎます。加算額の合計を引いた毎月の部分が、回数以上になるようにしてください。 |
| | 使用予定の年・月が非数字 | 使用予定の年と月は、0以上の整数で入力してください。 |
| | 使用予定の月 > 11 | 使用予定の月は、0〜11で入力してください。 |
| | 使用予定の合計が範囲外 | 使用予定は、1か月以上1,200か月（100年）以下で入力してください。 |
| | 残存価値が非数字 | 予想残存価値は、0円以上の整数で入力してください。 |
| | 残存価値 > 購入額 | 予想残存価値は、購入額以下で入力してください。 |
| | 所有物の種類が100文字超 | 所有物の種類は、100文字以内で入力してください。 |
| | 支払元口座がない | 支払元（現金・銀行口座）を追加してください。 |
| | 負債口座がない | 未払口座（クレジットカード・借入金）を追加してください。 |
| | 口座未選択 | 支払元と未払口座を選んでください。 |
| `InstallmentActionView`（繰上返済） | 手数料が 0 以上の整数でない | 手数料は0円以上の整数で入力してください。 |
| `InstallmentActionView`（条件変更） | 総額・回数が未入力または数値でない | 残りの支払総額と回数を入力してください。 |
| | 総額 < 残り元本 | 残りの支払総額は残りの元本以上である必要があります。 |
| | 予定を作れない | 回数は1回以上1,200回以下で、残りの支払総額は回数以上にしてください。 |

判定順と詳細は [07 §6.9、§6.12](07-screens-and-navigation.md#69-installmentregisterview分割払いを登録)。

### 3.2 保存時に出す画面固有の文言

| 画面 | 条件 | 文言 | 表示 |
|---|---|---|---|
| `SubscriptionQuickView` | 名前が空白のみ | サービス・契約名を入力してください。 | S（保存できませんでした） |

### 3.3 ロック・案内の文言（エラーではない）

| 画面 | 条件 | 文言 |
|---|---|---|
| `EditTransactionView` | `RecordLink.settlementPayment` | 分割払い・ローンの支払いの記録のため、ここでは変更できません。管理の「支払予定」で、日付の変更と、誤って確認した記録の取り消しができます。金額を変えるには、残りの条件の変更または繰上返済を使ってください。 |
| | `RecordLink.refunded` | 返金の記録があるため、変更できません。 |
| `InstallmentDetailView` | ボーナス払い | ボーナス払いの残りの条件は変更できません。取り消して、登録し直してください。 |
| | 契約が見つからない | この分割払いは見つかりません。 |
| `AnalyticsView` | 集計失敗（`summary == nil`） | 集計できません。エラーを確認して再読み込みしてください。 |
| | 実質コスト失敗 | 実質コストを計算できません。 |
| | 未払い合計の溢れ | 未払いの支払予定 計算不可 |
| | 口座未指定の取引あり | 口座未指定の取引があり、残高は未確定です。 |
| `FinanceAccountsView` | 同上 | 開始日以降に口座未指定の取引があります。残高は未確定です。 |
| 各画面 | 残高計算失敗 | 計算不可 |
| `FinanceContractsView` | 月額換算失敗 | 計算できません |
| `CommitmentCard` | 概要計算失敗 | 固定的な支払いを計算できません。 |
| `EntryView` | 有効なカテゴリなし | 設定でジャンルを追加してください。 |
| `WidgetEntryPanel` | 選択肢なし | 設定で支出ジャンルを追加してください。 |
| `EntryWidgetView` | スナップショットもエラー文もない | データを読み込めませんでした。 |
| `SettingsView` | 同期の重複 | 同期による重複を検出しました。最新の値を表示しています。重複データの変更・復元は開発者による確認が必要です。 |

## 4. 画面ごとの表示経路

| 画面・操作 | 経路 | 備考 |
|---|---|---|
| 起動（`PersonalKakeiboApp.start`） | F | 「家計簿を開けません」、本文 `エラー文 + "\n既存データは削除していません。"`、「再試行」 |
| `refresh()` | R | 失敗時は `summary`／`effective` を `nil`。自動確定だけ失敗したときは `"自動確定できませんでした：" + エラー文` を R に出し、処理を続ける |
| `EntryView` 保存、履歴の削除・取り消し、`CategoryView` の追加・改名・アーカイブ・並べ替え、`RemindersView` の削除・スキップ・有効切替、設定の復元 | R | `model.perform` |
| 設定の出力・復元プレビュー | R | `model.error` を直接設定 |
| `ScheduledPaymentsView` のスキップ、`FinanceContractsView` のまとめて確定 | R | `model.error` を直接設定 |
| `AnalyticsView.loadTrend` | R | 推移と年合計を空にする |
| `EditTransactionView`、`RefundEditorView`、`AccountEditorView`、`AccountMoneyActionView`、`PaymentActionView`、`RecordCorrectionView`、`InstallmentRegisterView`、`InstallmentDetailView`、`InstallmentActionView`、`RepairEditorView`、`QuickAccountView`、`CategoryBudgetEditor`、`PlanEditor`、`RecordPlanView`、`NotificationSettingsView` | I | |
| `ContractEditorView`、`AssetEditorView` | I と S | 同じ文言が赤字とアラート「保存できませんでした」の両方に出る |
| `SubscriptionQuickView` | S | アラート「保存できませんでした」、「閉じる」 |
| `MonthlyBudgetEditor`（設定タブとホームのシート） | S | アラート「操作できませんでした」、「閉じる」 |
| `QuickExpenseView` 準備 | F | 「入力画面を開けません」、エラー文、「再試行」 |
| `QuickExpenseView` 操作・復帰 | I | `entry.error`（赤、footnote）。テンキー画面と結果画面の両方 |
| Widget 操作 | W | caption2、赤、3行まで、`accessibilityLabel("操作できませんでした。" + エラー文)`。現在の `sessionID` のエラーだけ表示 |
| Widget タイムライン読み込み | Widget のエラー文 | `Label("支出を登録")` の下にエラー文 |

## 5. 成功・状態の文言

### 5.1 `KakeiboViewModel.message`

`message` は1つの共有状態で、`EntryView`（下部）、`HistoryView`（一覧上部）、`SettingsView`（ファイル欄）、`RemindersView`（一覧先頭）のすべてに表示される。テンキー操作と `clearAmount()` で `nil` に戻る。

| 文言 | 設定箇所 |
|---|---|
| `保存しました（端末保存）` + 残額 | `KakeiboViewModel.save`（入力タブ）、`KakeiboViewModel.record`（繰り返し収支の記録） |
| `更新しました` + 残額 | `KakeiboViewModel.update`（取引の編集） |
| `削除しました` + 残額 | `KakeiboViewModel.delete` |
| `起動時の初期ジャンルを設定しました` | `KakeiboViewModel.setDefaultCategory`（ジャンルの長押し） |
| `繰り返し収支を削除しました` | `KakeiboViewModel.deletePlan` |
| `復元しました（端末保存）` | `SettingsView`（確認して復元） |
| `出力しました` | `SettingsView`（`fileExporter` 成功） |

残額（`KakeiboViewModel.remainingText(categoryId:date:)`）：

- そのカテゴリに日額・月額予算のどちらもなければ空文字。
- あれば `"\n" + 日付（ja_JP、dateStyle .medium、Asia/Tokyo） + "・" + カテゴリ名`、続けて行ごとに `日額残り <金額>`、`月額残り <金額>`（設定がある方だけ）を `"\n"` で連結。
- 計算に失敗したら `"\n残額を計算できません：" + エラー文`。

返金の記録、契約・口座・所有物・分割払いの保存には成功文言がない（シートが閉じるだけ）。

### 5.2 その他の成功・状態表示

| 文言 | 画面 | 定義 |
|---|---|---|
| 通知時刻を保存しました | `NotificationSettingsView` | `NotificationSettingsView`（`message`） |
| 登録しました | 全画面入力・Widget の結果画面 | `QuickExpenseView.result`、`WidgetEntryPanel.result` |
| 保存中… | 入力タブの保存ボタン | `EntryView` |
| 読み込み中… | 起動中 | `PersonalKakeiboApp` |
| 準備中… | 全画面入力の準備中 | `QuickExpenseView` |
| ファイル処理中… | 設定の出力・プレビュー中 | `SettingsView` |
| iCloudの状態を確認中… | 設定の iCloud 欄（初期値） | `SettingsView` |

iCloud の状態（`PersonalKakeibo/Infrastructure/CloudAccount.swift`、`CloudAccount.description()`）：

| 状況 | 文言 |
|---|---|
| `KakeiboCloudContainer` が未設定 | 端末内に保存します。iCloud同期はこのビルドで設定されていません。 |
| `.available` | iCloudにログインしています。同期完了は確認していません。 |
| `.noAccount` | iCloudにログインしていません。端末内の記録は利用できます。 |
| `.restricted` | iCloudの利用が制限されています。端末内の記録は利用できます。 |
| `.temporarilyUnavailable` | iCloudを一時的に利用できません。時間をおいて確認してください。 |
| `.couldNotDetermine`、例外 | iCloudの状態を確認できません。通信や設定を確認してください。 |
| 未知の値 | iCloudの状態を確認できません。 |

通知の状態（`ReminderService.status`）は [08 §6.6](08-widget-and-notifications.md#66-状態文言reminderservicestatus) に一覧する。

### 5.3 確認ダイアログ

| タイトル | 本文 | ボタン | 画面 |
|---|---|---|---|
| 取引を削除しますか？ | `<金額>・<カテゴリ名>` | 削除（destructive）／キャンセル | `HistoryView` |
| 支払いの記録を取り消しますか？ | 「未確定に戻す」は、支払予定に戻します。自動記録の契約では、次の起動で再び記録されます。「スキップにする」は、この回を払わなかったものとして残し、取り消せません。 | 未確定に戻す／スキップにする（destructive）／キャンセル | `HistoryView`、`RecordCorrectionView`（分割払いでない契約） |
| 同上 | この回の記録（元本・利息・口座の動き）を消して、未確定の予定に戻します。 | 未確定に戻す／キャンセル | `RecordCorrectionView`（分割払い） |
| この予定をスキップしますか？ | なし | スキップ／キャンセル | `ScheduledPaymentsView` |
| 今月のサブスクをまとめて確定しますか？ | `N件・¥Xを記帳します。` | 支払いを確定／キャンセル | `FinanceContractsView` |
| 分割払いを取り消しますか？ | `未払いのN回分を取り消し、未払口座から残りの元本 X を戻します。確認済みの支払は変わりません。` | 取り消す（destructive）／やめる | `InstallmentDetailView` |
| 実行しますか？ | 繰上返済：`<支払額>を支払元の口座から支払い、未払口座から<残り元本>を引きます。手数料は<手数料>です。`／条件変更：`未払いのN回分を取り消し、新しい予定に作り直します。` | 実行／やめる | `InstallmentActionView` |
| サービス名を置き換えますか？ | `「<現在の名前>」を「<サービス名>」に置き換えます。他の入力内容はそのままです。` | キャンセル／置き換える | `SubscriptionServicePickerView` |
| 繰り返し収支を削除しますか？ | `<計画名>\n今後の予定と処理済み状態を削除します。記録済みの収支は残ります。` | 削除（destructive）／キャンセル | `RemindersView` |
| この回の予定をスキップしますか？ | なし | スキップ／キャンセル | `RemindersView` |
| ジャンル名を変更 | （名前入力欄） | 保存／キャンセル | `CategoryView` |

## 6. 開発仕様書との差異

`docs/development-specification.md` §4〜§5 は「保存失敗時は入力値を維持して理由を表示する」「『保存しました』は端末保存の成功を意味する」とする。コードは入力タブの失敗を R（ルートアラート）で出し、入力値を保持する。成功文言は「保存しました（端末保存）」で、末尾に予算残額を付ける。仕様書にない「更新しました」「削除しました」などの文言と、分割払い・契約系のエラー型（`FinanceError`、`PaymentRevertRefusal`）はコードで追加されたもの。

## 7. 未確定・コードから読めない事項

- `IntegrationError.unavailable` はアプリ・ローカルパッケージのどこからも送出されていない。残している理由はコードから読めない。
- `StoreError.changed` の文言が復元プレビュー以外（Widget 操作、繰り返し収支の記録）でも使われるのが意図どおりかは判断できない。
- メモ超過で `KakeiboError.invalidMemo` でなく `StoreError.invalidData` を出す `KakeiboViewModel.save`／`update` の挙動が意図どおりかは判断できない。
- `ContractEditorView` と `AssetEditorView` が同じエラーを赤字とアラートの両方に出す理由は、コード内にコメントがない。

## 関連

- [README.md](README.md)
- [01-system-overview.md](01-system-overview.md)
- [02-architecture.md](02-architecture.md)
- [03-domain-model.md](03-domain-model.md)
- [04-business-rules.md](04-business-rules.md)
- [05-persistence-and-backup.md](05-persistence-and-backup.md)
- [06-use-cases.md](06-use-cases.md)
- [07-screens-and-navigation.md](07-screens-and-navigation.md)
- [08-widget-and-notifications.md](08-widget-and-notifications.md)
- [10-build-test-ci-release.md](10-build-test-ci-release.md)
- [11-traceability.md](11-traceability.md)
