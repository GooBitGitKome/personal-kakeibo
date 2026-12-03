# 07 画面と画面遷移

この文書の範囲：アプリ本体（`PersonalKakeibo/App`、`PersonalKakeibo/Presentation`）の画面構成、タブ、遷移、各画面の項目・検証・操作・ダイアログ・アクセシビリティ識別子を、コードに基づいて記述する。
Widget と通知は [08-widget-and-notifications.md](08-widget-and-notifications.md)、エラー文言の全体一覧は [09-errors-and-messages.md](09-errors-and-messages.md) に分ける。
画面が呼ぶユースケースの中身は [06-use-cases.md](06-use-cases.md)、計算規則は [04-business-rules.md](04-business-rules.md) を参照する。

要件は次の OpenSpec を正とする：[app-navigation](../../openspec/specs/app-navigation/spec.md)、[registration-entry-points](../../openspec/specs/registration-entry-points/spec.md)、[fresh-start](../../openspec/specs/fresh-start/spec.md)、[history-contract-payments](../../openspec/specs/history-contract-payments/spec.md)、[recorded-payment-corrections](../../openspec/specs/recorded-payment-corrections/spec.md)、[monthly-commitment-overview](../../openspec/specs/monthly-commitment-overview/spec.md)、[subscription-quick-registration](../../openspec/specs/subscription-quick-registration/spec.md)、[subscription-service-selection](../../openspec/specs/subscription-service-selection/spec.md)、[installment-payments](../../openspec/specs/installment-payments/spec.md)、[bonus-payments](../../openspec/specs/bonus-payments/spec.md)、[number-field-units](../../openspec/specs/number-field-units/spec.md)、[ui-test-automation](../../openspec/specs/ui-test-automation/spec.md)。

## 1. 起動とルート構成

### 1.1 起動シーケンス

`PersonalKakeibo/App/PersonalKakeiboApp.swift`（`AppDelegate`、`PersonalKakeiboApp`）

| 段階 | 動作 |
|---|---|
| `AppDelegate` 生成 | `ReminderService()` を保持する。SwiftUI がストアを読む前に `UNUserNotificationCenter.delegate` を登録し、コールドスタート時の通知タップを取りこぼさない（[08](08-widget-and-notifications.md)）。 |
| `didFinishLaunching` | Info.plist に `KakeiboCloudContainer` があるときだけ `registerForRemoteNotifications()` を呼ぶ。 |
| `model == nil` かつ `startupError == nil` | `ProgressView("読み込み中…")` を表示し、`.task` で `start()` を呼ぶ。 |
| `start()` 通常起動 | `SharedStore.open(isWidget: false)` → `store.seed()` → `KakeiboViewModel(store:reminderService:)`。 |
| `start()` UI テスト起動 | `UserDefaults` の `uiTestScenario` があれば `UITestScenario.makeStore(named:)`（メモリ上ストア）と `UITestScenario.isolatedDefaults()` を使う。 |
| 起動失敗 | `ContentUnavailableView`：ラベル「家計簿を開けません」（`exclamationmark.triangle`）、説明 `startupError + "\n既存データは削除していません。"`、ボタン「再試行」→ `start()`。 |
| 起動成功 | `ContentView(model:)` を表示する。 |

ルートの `WindowGroup` 全体に `.environment(\.locale, Locale(identifier: "ja_JP"))` と `.environment(\.timeZone, TimeZone(identifier: "Asia/Tokyo")!)` を設定する。

### 1.2 ディープリンクと全画面入力

`PersonalKakeiboApp`（`.onOpenURL`、`.fullScreenCover`）

- `QuickEntryRoute.matches(url)` が真のとき、`quickEntryToken = UUID()`、`quickEntryPresented = true`。
- `.fullScreenCover` で `QuickExpenseView(model:).id(quickEntryToken)` を表示する。トークンを毎回変えるので、開くたびに新しい画面状態になる。
- 閉じたとき（`onDismiss`）に `model.refresh()`。
- URL 形式と判定規則は [08 §4](08-widget-and-notifications.md#4-ディープリンクと全画面入力quickentryroute)。

### 1.3 ContentView

`PersonalKakeibo/Presentation/ContentView.swift`（`ContentView`）

| 要素 | 内容 |
|---|---|
| 初回案内 | `model.shouldShowWelcome` が真なら `FreshStartView`、偽なら `TabView`。 |
| ルートシート | `.sheet(item: $model.registration)`。`RegistrationRoute` ごとに `.subscription` → `SubscriptionQuickView`、`.installment` → `InstallmentRegisterView`、`.asset` → `AssetEditorView(existing: nil)`。 |
| 復帰時更新 | `scenePhase` が `.active` になると `model.refresh()`。 |
| ルートアラート | タイトル「操作できませんでした」、ボタン「閉じる」、本文 `model.error`。`model.error != nil` で表示し、閉じると `nil` に戻す。 |

### 1.4 タブ

`ContentView`（`TabView(selection: $model.selectedTab)`）。各タブは独立した `NavigationStack` を持つ。初期値は `selectedTab = 0`（`KakeiboViewModel`）。

| tag | ラベル | SF Symbol | ルート画面 | NavigationStack |
|---|---|---|---|---|
| 0 | 入力 | `plus.circle` | `EntryView` | パスなし |
| 1 | 履歴 | `list.bullet` | `HistoryView` | パスなし |
| 2 | ホーム | `chart.pie` | `AnalyticsView` | パスなし |
| 3 | 管理 | `square.grid.2x2` | `MenuView` | `path: $model.managementPath` |
| 4 | 設定 | `gearshape` | `SettingsView` | パスなし |

`docs/development-specification.md` §5 は「入力・履歴・集計・設定の4画面」とする。コードは5タブで、集計画面は「ホーム」、管理タブが追加されている。

### 1.5 ManagementDestination（管理タブのパス）

`PersonalKakeibo/Presentation/KakeiboViewModel.swift`（`ManagementDestination`）、`ContentView`（`navigationDestination(for:)`）

| case | 遷移先 |
|---|---|
| `.accounts` | `FinanceAccountsView` |
| `.payments` | `ScheduledPaymentsView` |
| `.contracts` | `FinanceContractsView` |
| `.assets` | `FinanceAssetsView` |
| `.reminders` | `RemindersView` |

プログラムによる遷移は、パスを置き換えてからタブを切り替える。

| 呼び出し | 設定内容 | 定義 |
|---|---|---|
| `openPaymentsInManagement()` | `managementPath = [.payments]`、`selectedTab = 3` | `FinanceViewModel.swift`（`KakeiboViewModel` 拡張） |
| `openReminders()` | `selectedTab = 3`、`managementPath = [.reminders]`、`refresh()` | `KakeiboViewModel` |
| `CommitmentCard` の行 | `contractFilter = filter`、`managementPath = [.contracts]`、`selectedTab = 3` | `CommitmentCard.swift`（`CommitmentCard.row`） |

### 1.6 RegistrationRoute（ルート登録シート）

`KakeiboViewModel.swift`（`RegistrationRoute`）。`String` raw value：`subscription`、`installment`、`asset`。`id` は raw value。

すべての入口は `model.registration` を設定するだけで、現在のタブと画面は動かない。入口は次のとおり。

| 入口 | 定義 |
|---|---|
| 初回案内のボタン（契約・分割払い・所有物） | `ContentView`（`FreshStartView` の各クロージャ） |
| 管理タブ「すぐ登録」セクション | `FinanceHubView.swift`（`MenuView`） |
| ホームと管理のツールバー「＋」メニュー | `FinanceHubView.swift`（`RegistrationMenu`） |
| 契約一覧の空表示ボタン（絞り込みが `.subscription` / `.installmentAndLoan` のとき） | `FinanceContractsView.swift`（`FinanceContractsView`） |

契約一覧の「分割払いを登録」ボタンと「契約を追加」ボタンは例外で、ルートシートでなく `FinanceContractsView` 自身の `.sheet` で開く。

### 1.7 初回案内（FreshStartView）

`ContentView.swift`（`FreshStartView`）、表示条件は `KakeiboViewModel.shouldShowWelcome`。

表示条件：`hasLoadedSnapshot` が真、`preferences.hasCompletedWelcome` が偽、かつ次がすべて空。`transactions`、`budgets`、`categoryBudgets`、`recurringPlans`、`occurrences`、`importedPayments`、`finance.accounts`、`finance.contracts`、`finance.assets`、`finance.payments`、`finance.repairs`、`finance.refunds`、`finance.postings`。カテゴリは条件に含まない（`seed()` で既定カテゴリが入るため）。

| 要素 | 内容 |
|---|---|
| ナビゲーションタイトル | はじめに |
| 画像 | `square.and.pencil`（`.accessibilityHidden(true)`） |
| 見出し | 新しい家計簿を始める |
| 説明 | 最初に記録したいものを選んでください。後から管理画面でも追加できます。 |
| ボタン（順） | 「収支を記録する」（`.borderedProminent`）→ `completeWelcome()`、`selectedTab = 0`／「サブスクリプションを追加」→ `completeWelcome()`、`registration = .subscription`／「分割払いを登録」→ `.installment`／「所有物を追加」→ `.asset`／「後で始める」（`.plain`）→ `completeWelcome()` のみ |
| レイアウト | `ScrollView` 内、`maxWidth: 520`、padding 24 |

`completeWelcome()` は `UserDefaults` の `hasCompletedWelcome` を `true` にする（`DevicePreferences.completeWelcome`）。

### 1.8 遷移図

```mermaid
flowchart TD
    Launch[起動 PersonalKakeiboApp] -->|失敗| StartErr[家計簿を開けません / 再試行]
    Launch -->|成功| CV{shouldShowWelcome}
    CV -->|真| Fresh[FreshStartView はじめに]
    CV -->|偽| Tabs[TabView]
    Fresh -->|収支を記録する| T0
    Fresh -->|サブスク/分割/所有物| RegSheet
    Tabs --> T0[0 入力 EntryView]
    Tabs --> T1[1 履歴 HistoryView]
    Tabs --> T2[2 ホーム AnalyticsView]
    Tabs --> T3[3 管理 MenuView]
    Tabs --> T4[4 設定 SettingsView]

    RegSheet[[ルートシート RegistrationRoute]]
    RegSheet --> SubQ[SubscriptionQuickView]
    RegSheet --> InstReg[InstallmentRegisterView]
    RegSheet --> AssetEd[AssetEditorView]
    SubQ -->|push| Picker[SubscriptionServicePickerView]
    InstReg -->|sheet| QAcc[QuickAccountView]

    T1 -->|行タップ sheet| EditTx[EditTransactionView]
    T1 -->|スワイプ 返金 sheet| Refund[RefundEditorView]
    T1 -->|支払予定行 / 管理で変更| Pay
    EditTx -->|管理の「支払予定」を開く| Pay

    T2 -->|＋| RegSheet
    T2 -->|予算を設定/変更 sheet| BudgetSheet[MonthlyBudgetSheet]
    T2 -->|CommitmentCard 行| Contracts

    T3 -->|＋ / すぐ登録| RegSheet
    T3 -->|.accounts| Accounts[FinanceAccountsView]
    T3 -->|.payments| Pay[ScheduledPaymentsView]
    T3 -->|.contracts| Contracts[FinanceContractsView]
    T3 -->|.assets| Assets[FinanceAssetsView]
    T3 -->|.reminders| Rem[RemindersView]
    Accounts -->|sheet| AccEd[AccountEditorView]
    Accounts -->|sheet| Money[AccountMoneyActionView]
    Pay -->|sheet| PayAct[PaymentActionView]
    Pay -->|処理済み recorded sheet| Corr[RecordCorrectionView]
    Contracts -->|sheet| ConEd[ContractEditorView]
    Contracts -->|sheet| InstReg
    Contracts -->|totalPayment あり sheet| InstDet[InstallmentDetailView]
    Contracts -->|push 支払予定を確認| Pay
    ConEd -->|push| Picker
    InstDet -->|sheet| InstAct[InstallmentActionView]
    Assets -->|sheet| AssetEd
    Assets -->|sheet| Repair[RepairEditorView]
    Rem -->|sheet| PlanEd[PlanEditor]
    Rem -->|sheet| RecPlan[RecordPlanView]
    Rem -->|push| Notif[NotificationSettingsView]

    T4 -->|push| Cat[CategoryView]
    T4 -->|push| BudSet[BudgetSettingsView]
    T4 -->|push| Notif
    BudSet -->|sheet| CatBud[CategoryBudgetEditor]

    URL[personalkakeibo://quick-entry] -->|fullScreenCover| Quick[QuickExpenseView]
    Notification[通知タップ] -->|openReminders| Rem
```

## 2. 共通部品

### 2.1 MonthControl

`ContentView.swift`（`MonthControl`）。履歴・ホーム・設定（月間予算）・`MonthlyBudgetSheet` で使う。

| 要素 | 内容 |
|---|---|
| 左ボタン | `chevron.left`、最小 44×44、`accessibilityLabel("前の月")` → `model.moveMonth(-1)` |
| 中央ボタン | `model.month.key`（`yyyy-MM`）、`accessibilityLabel("年月を選択、" + key)` → シートを開く |
| 右ボタン | `chevron.right`、最小 44×44、`accessibilityLabel("次の月")` → `model.moveMonth(1)` |
| シート | タイトル「年月を選択」、`TransactionCalendar(selectsVisibleMonth: true)`、注記「カレンダーの年月を押すと、年と月を選択できます。」、「キャンセル」「完了」（`model.selectMonth(selectedDate)`）。`.presentationDetents([.large])` |

`moveMonth`／`selectMonth` は `month` を変えて `refresh()` する（`KakeiboViewModel`）。

### 2.2 EntryControls

`PersonalKakeibo/Presentation/EntryControls.swift`

| 部品 | 仕様 |
|---|---|
| `CategoryButtons` | 3列 `LazyVGrid`（間隔 8）。各ボタン最小高 52。選択中は `Color.accentColor` 背景と白文字、`.isSelected` トレイト。`defaultId` と一致するボタンに `Label("初期値", systemImage: "star.fill")`。`setDefault` があるときだけ `LongPressGesture(minimumDuration: 0.6)` と `accessibilityAction(named: "初期ジャンルに設定")` を付ける。 |
| `RecordedDatePicker` | 行ボタン（`Label("日付", systemImage: "calendar")` と日付、最小高 44）。シート「日付を選択」に `TransactionCalendar`（取引のある日付に点）と注記「ドットがある日は収支の入力があります」、「完了」ボタン。`.presentationDetents([.large])`。 |
| `TransactionCalendar` | `UICalendarView` の `UIViewRepresentable`。カレンダー・タイムゾーンは `Month.calendar`（Asia/Tokyo）、ロケール `ja_JP`、単一日付選択。記録日に `.default(color: .systemBlue, size: .small)` の装飾。`selectsVisibleMonth` が真なら表示月を変えるだけで `date` を更新する。 |
| `dismissKeyboardOnSwipe()` | `scrollDismissesKeyboard(.interactively)` と `DragGesture(minimumDistance: 24)`。終了時に縦移動が 35pt を超え、かつ横移動の絶対値より大きいとき `resignFirstResponder` を送る。 |

### 2.3 UnitField

`PersonalKakeibo/Presentation/UnitField.swift`（`UnitField`）

- `LabeledContent`：左に項目名 `title`、右に `TextField` と単位 `unit`（単位テキストは `.accessibilityHidden(true)`）。
- `TextField(title, text:, prompt: Text(prompt))`、`prompt` の既定は `"0"`。`.keyboardType(.numberPad)`、右寄せ。
- `accessibilityLabel("\(title)（\(unit)）")`、`accessibilityIdentifier(identifier)` は TextField 自体に付く。
- `focus` が渡されたときだけ `.focused(focus)` を付ける。

### 2.4 金額表示

`KakeiboViewModel.swift`（`yen`）：`amount.formatted(.number) + "円"`。契約一覧などの一部は `.currency(code: "JPY").precision(.fractionLength(0))` を使う（`FinanceContractsView`）。

## 3. 入力タブ（EntryView）

`ContentView.swift`（`EntryView`）、状態は `KakeiboViewModel`（`type`、`amount`、`categoryId`、`date`、`memo`、`selectedAccountId`、`isSavingsEligible`、`isSaving`、`message`）。ナビゲーションタイトル「収支を入力」（inline）。

| 順 | 要素 | 内容 |
|---|---|---|
| 1 | 収支区分 | セグメント `Picker("収支区分")`：「支出」`.expense`／「収入」`.income`。変更時に `selectDefaultCategory()`。 |
| 2 | 金額表示 | `"0円"` または `amount + "円"`、`.largeTitle`、`minimumScaleFactor(0.5)`、`accessibilityLabel("入力金額 " + 値 + "円")`。 |
| 3 | 全消去 | `xmark.circle`、44×44、`accessibilityLabel("金額を全消去")`、`amount` が空なら無効 → `clearAmount()` |
| 4 | テンキー | 3列：`1 2 3 / 4 5 6 / 7 8 9 / 00 0 ⌫`、各最小高 52。タップで `message = nil`。`⌫` は末尾1文字削除、それ以外は `appendAmount(digit)`。ラベル：`⌫`→「1桁削除」、`00`→「ゼロを2桁入力」。 |
| 5 | ジャンル | 候補 `choices` が空なら「設定でジャンルを追加してください。」。あれば見出し「ジャンル」、`CategoryButtons`（長押しで `setDefaultCategory`）、注記「長押しで起動時の初期ジャンルに設定」。 |
| 6 | 日付 | `RecordedDatePicker` |
| 7 | 支払元・入金先 | 有効口座があるときだけ。`Picker` 先頭「未指定」（`nil`）、以降 `activeAccounts`（名前昇順、アーカイブ除外、種類は問わない）。 |
| 8 | メモ | `TextField("メモ（任意・1,000文字まで）", axis: .vertical)` |
| 9 | 節約可能 | `Toggle("節約可能")`、ヒント「節約できる取引として記録します。保存成功後はオフに戻ります。」 |
| 下部 | メッセージと保存 | `safeAreaInset(edge: .bottom)`。`model.message` があれば footnote で表示（`.updatesFrequently`）。保存ボタン「保存」／保存中「保存中…」、最小高 48。 |

入力規則：

- `appendAmount`：数字のみ、かつ `amount.count + digits.count <= 19` のときだけ追加。
- `choices`：`type` が一致し非アーカイブのカテゴリを `sortOrder` 昇順。
- `selectDefaultCategory()`：端末の初期ジャンル（`DevicePreferences.defaultCategory(for:)`）が候補にあればそれ、なければ先頭。
- 保存無効条件：`isSaving || amount.isEmpty || categoryId == nil`。無効時は灰色背景。
- 保存：メモのフォーカスを外し `model.save()`。成功すると `amount`・`memo` を空、`isSavingsEligible = false`、初期ジャンルを再選択し、`message = "保存しました（端末保存）" + remainingText(...)`。失敗は `perform` によりルートアラート。日付・区分・支払元は保持する。
- 背景 `systemGroupedBackground`、本体 `maxWidth: 600`、`dismissKeyboardOnSwipe()`。

## 4. 履歴タブ（HistoryView）

`ContentView.swift`（`HistoryView`）。タイトル「履歴」、`.refreshable { model.refresh() }`。ローカル状態：`filter: UUID?`、`savingsOnly`、`editing`、`deleting`、`refunding`、`reverting`。

### 4.1 一覧の構成（上から）

| 順 | 要素 | 内容 |
|---|---|---|
| 1 | `MonthControl` | |
| 2 | 当月の総支出 | `"当月の総支出 " + yen(summary.expense)`（`summary` があるとき） |
| 3 | メッセージ | `model.message`（secondary） |
| 4 | ジャンル絞り込み | `Picker("ジャンルで絞り込み")`：「すべて」＋全カテゴリ（アーカイブ含む）を `名前 + "（収入）"/"（支出）"` |
| 5 | 節約絞り込み | `Toggle("節約可能な取引のみ")` |
| 6 | 支払予定セクション | 当月の `phase == .scheduled` 行があるとき。ヘッダ「支払予定（総支出に含みません）」 |
| 7 | 空表示 | 統合一覧が空なら「この月の取引はありません。」 |
| 8 | 統合一覧 | 取引行と、記録済みの分割・返済の支払い行 |
| 9 | 返金行 | `finance.refunds` のうち当月の日付のもの：「返金 <金額>」、日付、メモ（あれば）。統合一覧の後ろに別に並ぶ |

- 取引行の対象：`model.monthly`（当月の取引）を `filter` と `savingsOnly` で絞る。
- 支払い行（`FinanceRules.historyPayments`）は `filter == nil` かつ `!savingsOnly` のときだけ出す。絞り込み中は支払予定セクションも記録済み支払い行も出ない。
- 統合一覧の順序：日付の新しい順。同じ日付では取引を先、同種の中では元の順序を保つ（`HistoryView.items`）。

### 4.2 取引行

`HistoryView.transactionRow`。タップで `EditTransactionView` シート。

表示：`"収入 "/"支出 " + 金額`、カテゴリ名（不明なら「不明なジャンル」）、日付、管理タグ（あれば `Label(tag, systemImage: "tag")`、青）、「節約可能」（`leaf`、緑）、メモ。

管理タグ（`KakeiboViewModel.managementTag(for:)`）：

| 条件 | タグ |
|---|---|
| 支払予定の `transactionId` が一致し契約がある | `"管理・" + 種類 + "：" + 契約名`（種類はサブスクなら「サブスク」、他は `ContractKind.label`） |
| 所有物の購入／売却取引 | `"管理・所有物：" + 所有物名` |
| 修理の取引 | `"管理・修理：" + 所有物名` |
| 上記以外で `source == .lifecost` | `"管理"` |

スワイプ操作は `model.recordLink(of:)`（[04](04-business-rules.md) の `RecordLink`）で決まる。

| RecordLink | スワイプボタン |
|---|---|
| `.none` | 「削除」（destructive）→ 削除確認 |
| `.simplePayment` | 「削除」（destructive）→ 取り消し確認（revert） |
| `.settlementPayment` | 「管理で変更」→ `openPaymentsInManagement()` |
| `.refunded` | なし |

加えて、支出の行には常に「返金」→ `RefundEditorView`。

### 4.3 支払予定行と記録済み支払い行

| 行 | 内容 | 操作 | 識別子 |
|---|---|---|---|
| 支払予定（`scheduledRow`） | 契約名、`Label("未確定", systemImage: "clock")`、`"予定 " + 金額`、日付、`"支払元 " + 口座名`（あれば） | タップで `openPaymentsInManagement()`。ヒント「管理の支払予定を開きます」 | `history.scheduled` |
| 記録済みの分割・返済（`recordedPaymentRow`） | `"分割・返済の支払い " + 金額`、契約名、日付、`"元本 X・利息 Y"`、利息 > 0 なら「うち利息は、同じ日の支出に計上済みです。」、支払元 | 表示専用。`.accessibilityElement(children: .combine)`、ヒント「表示専用です」 | `history.payment` |

### 4.4 ダイアログ

| 種類 | タイトル | ボタン | 本文 | 処理 |
|---|---|---|---|---|
| 削除確認 `confirmationDialog`（タイトル表示） | 取引を削除しますか？ | 「削除」（destructive）、「キャンセル」 | `yen(金額) + "・" + カテゴリ名` | `model.delete(id)`。成功で `message = "削除しました" + remainingText` |
| 取り消し確認 `confirmationDialog`（タイトル表示） | 支払いの記録を取り消しますか？ | 「未確定に戻す」、「スキップにする」（destructive）、「キャンセル」 | 「「未確定に戻す」は、支払予定に戻します。自動記録の契約では、次の起動で再び記録されます。「スキップにする」は、この回を払わなかったものとして残し、取り消せません。」 | `model.perform { revertRecordedPayment(payment, to: .pending / .skipped) }`。失敗はルートアラート |

### 4.5 EditTransactionView（取引を編集）

`ContentView.swift`（`EditTransactionView`）。シート、タイトル「取引を編集」、`dismissKeyboardOnSwipe()`。

| 順 | 要素 | 識別子 |
|---|---|---|
| 1 | 区分テキスト「支出」/「収入」（変更不可） | |
| 2 | ロック理由セクション（`lockedReason` があるとき）と、`.settlementPayment` のときボタン「管理の「支払予定」を開く」（`dismiss()` → `openPaymentsInManagement()`） | `edit.lockedReason`、`edit.openPayments` |
| 3 | `TextField("金額")`（numberPad） | `edit.amount` |
| 4 | `CategoryButtons`：同じ区分で、非アーカイブまたは現在のカテゴリ。`sortOrder` 昇順 | |
| 5 | `RecordedDatePicker` | |
| 6 | `TextField("メモ", axis: .vertical)` | `edit.memo` |
| 7 | `Toggle("節約可能")` | `edit.savings` |
| 8 | エラー（赤字） | |
| ツールバー | 「キャンセル」、「保存」 | `edit.save` |

ロック理由（`RecordLink.isLocked` が真のとき全項目と保存を無効化）：

| RecordLink | 文言 |
|---|---|
| `.settlementPayment` | 分割払い・ローンの支払いの記録のため、ここでは変更できません。管理の「支払予定」で、日付の変更と、誤って確認した記録の取り消しができます。金額を変えるには、残りの条件の変更または繰上返済を使ってください。 |
| `.refunded` | 返金の記録があるため、変更できません。 |
| `.none`、`.simplePayment` | なし（編集可） |

保存は `model.update(entry, amount:category:date:memo:isSavingsEligible:)`。支払元は編集できず、既存の取引ポスティングの口座を引き継ぐ。成功で閉じ、`message = "更新しました" + remainingText`。失敗はフォーム内の赤字。

### 4.6 RefundEditorView（返金を記録）

`ContentView.swift`（`RefundEditorView`）。項目順：「元の支出 <金額>」、`TextField("返金額")`（numberPad）、`DatePicker("返金日")`、`Picker("返金先")`（「未指定」＋有効口座）、`TextField("メモ")`、エラー。ツールバー「キャンセル」「保存」→ `model.refund(transactionId:amount: AmountValidator.parse(amount), date:accountId:memo:)`。失敗はフォーム内の赤字。成功メッセージはない。

## 5. ホームタブ（AnalyticsView）

`ContentView.swift`（`AnalyticsView`）。タイトル「ホーム」、ツールバー `.primaryAction` に `RegistrationMenu`。

| 順 | 要素 |
|---|---|
| 1 | `MonthControl` |
| 2 | `CommitmentCard`（予算ボタンで `MonthlyBudgetSheet` シート） |
| 3 | 表示モード `Picker("表示")`（セグメント）。`HomeMode`：`.real = "実家計簿"`、`.effective = "実質家計簿"`。初期値 `.real`、画面ローカル状態（保存しない） |
| 4 | モード別の内容（下表） |
| 5 | 「これからの支払い」セクション |
| 6 | 「契約の期限」セクション |

`.task(id: trendTaskID)` で `loadTrend()`。`trendTaskID` は `month.key + 取引件数 + 支払予定件数 + 所有物件数` の文字列連結。`loadTrend()` 失敗時は推移を空にし `model.error` を設定する（ルートアラート）。

### 5.1 実家計簿モード（`realContent`）

`summary` が `nil` なら「集計できません。エラーを確認して再読み込みしてください。」

| セクション | 内容 |
|---|---|
| 当月の実収支（利用日基準） | 「収入 X」「支出 X」「収支 X」「未払いの支払予定 X」。未払いは当月期日の `pendingPayments` の `expectedAmount` 合計、加算が溢れたら「計算不可」 |
| 口座とカード | `accountBalancesIncomplete` なら橙字「口座未指定の取引があり、残高は未確定です。」。各有効口座「名前 残高」（計算不可なら「計算不可」） |
| カテゴリ別支出 | 支出 > 0 のカテゴリがなければ「支出はありません。」、あれば `SectorMark` 円グラフ（高さ 220、`.accessibilityHidden(true)`）。続けて `expensesByCategory` にあるカテゴリを「名前 金額」でテキスト表示 |
| 選択年の収支 | 選択月の年の1〜12月合計「収入 X」「支出 X」 |
| 12か月の推移 | 選択月を含む過去12か月の収入／支出の並列 `BarMark`（高さ 230、非表示）と、各月「yyyy-MM：収入 X／支出 Y」 |

### 5.2 実質家計簿モード（`effectiveContent`）

`model.effective` が `nil` なら「実質コストを計算できません。」

| セクション | 内容 |
|---|---|
| 当月の実質生活コスト | 「継続契約 X」「所有物 X」「合計 X」（headline）、注記「契約の比較用月額 約X」 |
| 12か月の実質コスト | `BarMark`（非表示）と各月「yyyy-MM X」 |

「契約の比較用月額」は、終了済み・ローン・分割払いを除く契約の `interval.monthlyEquivalent(expectedAmount)` の合計を `Decimal` から `int64Value` にしたもの（`AnalyticsView.normalizedContracts`）。

### 5.3 共通セクション

| セクション | 内容 |
|---|---|
| これからの支払い | 選択月初から12か月先の月初未満に期日がある `pendingPayments` の先頭12件を「契約名・日付・金額」で表示。なければ「予定はありません。」。契約が見つからなければ名前は「支払予定」 |
| 契約の期限 | 終了でない契約のうち `renewalDate` か `cancellationDeadline` が今日〜今日+30日（両端含む）にあるものを「契約名・更新または解約期限を確認」 |

### 5.4 CommitmentCard

`PersonalKakeibo/Presentation/CommitmentCard.swift`（`CommitmentCard`）。セクション「今月の予算と固定的な支払い」。値は `FinanceRules.commitmentOverview(contracts:pendingPayments:month:budget:)`（[04](04-business-rules.md)）。計算失敗時は「固定的な支払いを計算できません。」

| 行 | 表示 | 識別子 |
|---|---|---|
| 予算（設定あり） | 「月間予算 X・使用額 Y・残額 Z」と `ProgressView`（`min(1, 支出/予算)`、非表示）、結合要素 | `commitment.budget` |
| 予算ボタン（設定あり） | 「予算を変更」 | `commitment.setBudget` |
| 予算（未設定） | 「月間予算は未設定です。」 | `commitment.budget` |
| 予算ボタン（未設定） | 「予算を設定」 | `commitment.setBudget` |
| 月額換算 | 「サブスク等の月額換算の目安」「約X」→ 絞り込み `.subscription` | `commitment.estimate` |
| 未確定サブスク | 「今月の未確定のサブスク」「N件・X」→ `.subscription` | `commitment.unconfirmed` |
| 分割・借入 | 「分割・借入の今月の支払予定」「X」→ `.installmentAndLoan` | `commitment.installment` |
| 合計 | 「固定的な支払いの合計」「約X」、`budgetPercent` があれば「予算の N%」または赤字「予算を超えています（予算の N%）」 | `commitment.total` |
| 注記 | 月額換算は、年額や変動額を含む概算で、実際の請求額とは異なります。分割・借入は、今月が支払日で未確定の予定額です。 | |

行ボタンは `chevron.right`（非表示）付きで、§1.5 のとおり管理タブの契約一覧へ移る。

### 5.5 MonthlyBudgetSheet と MonthlyBudgetEditor

`CommitmentCard.swift`（`MonthlyBudgetSheet`）、`PersonalKakeibo/Presentation/MonthlyBudgetEditor.swift`（`MonthlyBudgetEditor`）

- シート：タイトル「月間予算」（inline）、セクション「月間予算」に `MonthControl` と `MonthlyBudgetEditor(onSaved: dismiss)`、ツールバー「閉じる」、`dismissKeyboardOnSwipe()`。
- エディタ：予算があれば「予算 X」「使用額 Y」「残額 Z」「使用率 N.N%」（小数1桁）と `ProgressView`。なければ「予算未設定」。`TextField("予算額")`（`budget.amount`）、ボタン「予算を保存」（`budget.save`）。
- 保存：`model.setBudget(text)` → 欄を空 → `model.refresh()` → `onSaved()`。失敗はエディタ自身のアラート（タイトル「操作できませんでした」、「閉じる」）。ルートアラートはシートの上に出ないため。
- 設定タブでも同じエディタを使う（`onSaved` は空）。

## 6. 管理タブ

### 6.1 MenuView と RegistrationMenu

`PersonalKakeibo/Presentation/FinanceHubView.swift`（`MenuView`、`RegistrationMenu`）。タイトル「管理」、ツールバーに `RegistrationMenu`。

| セクション | 行 | 動作 | 識別子 |
|---|---|---|---|
| すぐ登録 | サブスクを追加 | `registration = .subscription` | `registration.quick.subscription` |
| | 分割払いを登録 | `.installment` | `registration.quick.installment` |
| | 所有物を追加 | `.asset` | `registration.quick.asset` |
| 家計を管理 | 口座・カード・振替 | `.accounts` | |
| | 支払予定 | `.payments` | |
| 生活コストを管理 | サブスク・分割払い・保険 | `.contracts` | |
| | 所有物・修理費 | `.assets` | |
| 予定と通知 | リマインダー | `.reminders` | |

`RegistrationMenu`：`Menu`、ラベル `plus`（最小 44×44）、`accessibilityLabel("登録")`、識別子 `registration.menu`。項目「サブスクを追加」（`registration.menu.subscription`）、「分割払いを登録」（`registration.menu.installment`）、「所有物を追加」（`registration.menu.asset`）。

### 6.2 FinanceAccountsView（口座・カード）

`FinanceHubView.swift`（`FinanceAccountsView`、`AccountEditorView`、`AccountMoneyActionView`）。タイトル「口座・カード」。

| 要素 | 内容 |
|---|---|
| 警告 | `accountBalancesIncomplete` なら橙字「開始日以降に口座未指定の取引があります。残高は未確定です。」 |
| 口座と開始残高 | 全口座（アーカイブ含む、保存順）。行：名前、`kind.label` ＋（アーカイブなら「・アーカイブ済み」）、右に残高または「計算不可」。タップで編集シート。末尾「口座を追加」 |
| 残高を動かす | 「口座間振替」→ `.transfer`、「カード引落を記録」→ `.cardSettlement`、注記「振替とカード引落は収入・支出へ再計上しません。」 |

`AccountEditorView`（タイトル「口座を追加」／「口座を編集」）：

| 項目 | 初期値 | 備考 |
|---|---|---|
| `TextField("口座名")` | 既存名または空 | |
| `Picker("種類")` | `.cash` | `AccountKind.allCases`（現金／銀行口座／クレジットカード／借入金） |
| `DatePicker("残高の開始日")` | 今日 | |
| `TextField` | `"0"` | 負債種別なら「開始時の未払額」、それ以外「開始残高」 |
| `Toggle("アーカイブ")` | | 既存口座のみ |
| 注記 | | 開始日より前の取引は残高へさかのぼって加算しません。 |

保存：`Int64(balance)` が取れて 0 以上でなければ `FinanceError.invalid`。`model.saveAccount`。エラーはフォーム内の赤字。保存後、`selectedAccountId` が未設定で負債でない口座なら、入力画面の支払元にその口座を選ぶ（`KakeiboViewModel.saveAccount`）。

`AccountMoneyActionView`（タイトル「口座間振替」／「カード引落」）：

| 項目 | 振替 | カード引落 |
|---|---|---|
| 1つ目 Picker | 「振替元」：負債でない有効口座 | 「カード」：クレジットカード |
| 2つ目 Picker | 「振替先」：負債でない有効口座 | 「引落口座」：銀行口座・現金 |
| 金額・日付 | `TextField("金額")`、`DatePicker("日付")` | 同左 |

各 Picker の先頭は「選択」（`nil`）。確定ボタン「記録」：口座未選択は `FinanceError.missing`、金額は `AmountValidator.parse`。`model.transfer` または `model.settleCard`。エラーは赤字。

### 6.3 ScheduledPaymentsView（支払予定）

`FinanceHubView.swift`（`ScheduledPaymentsView`、`PaymentActionView`）。タイトル「支払予定」。

| セクション | 内容 |
|---|---|
| 未払いの予定 | `pendingPayments`（期日昇順、同日は id 文字列順）。空なら「予定はありません。」。行：契約名（なければ「支払予定」）、「日付・予定 X」、ボタン「支払いを確認」（`.borderedProminent`）。契約の `totalPayment == nil`（分割払いでない）ときだけ「予定を編集」「スキップ」 |
| 処理済み | `status != .pending` を期日の新しい順。行：契約名と詳細。`status == .recorded` の行だけボタンで `RecordCorrectionView` を開く。識別子 `"payment.recorded." + 契約名`（契約がなければ `"payment.recorded."`） |

処理済みの詳細文字列（`processedDetail`）：`期日 + "・" + status.rawValue`。記録済みならさらに `"・支払日 " + 支払日` と `"・" + 実額`。支払日は取引の `occurredAt`、取引がなければ `settlementEventId` に一致する `.loanSettlement` ポスティングの日付。`status.rawValue` は英語の `recorded`／`skipped`／`cancelled` がそのまま表示される。

スキップ確認：`confirmationDialog("この予定をスキップしますか？")`、「スキップ」→ `model.skipPayment`（失敗は `model.error`）、「キャンセル」。

`PaymentActionView`（タイトル「支払いを確認」／「予定を編集」）：

| 項目 | 確認（`recording == true`） | 予定編集 |
|---|---|---|
| 見出し | 契約名 | 契約名 |
| 金額 | 「実際の支払額」、初期 `expectedAmount` | 「予定額」 |
| 日付 | 「支払日」、初期は今日 | 「予定日」、初期 `dueDate` |
| 支払元 | 「未指定」＋負債でない有効口座＋クレジットカード（借入金は出ない）。初期は契約の `paymentAccountId`、なければ `selectedAccountId` | なし |
| 元本 | 契約種別が `.loan`／`.installment` のとき `TextField("元本返済額")`。初期は `suggestedSplit` の元本、なければ予定額。注記「差額を利息として支出に計上します。借入金口座は契約で設定してください。」、分割払い（`totalPayment` あり）なら加えて「元本の初期値は支払予定の内訳です。最終回では、残りの元本をすべて返済します。」 | なし |
| 支出カテゴリ | 非アーカイブの支出カテゴリ。初期は契約のカテゴリ | なし |
| メモ | `TextField("メモ")` | なし |

保存：`AmountValidator.parse(amount)`。確認なら `model.recordPayment(... principal: finite ? Int64(principal) : nil ...)`、予定編集なら `model.editPayment(amount:dueDate:)`。エラーは赤字。

### 6.4 RecordCorrectionView（記録を訂正）

`PersonalKakeibo/Presentation/RecordCorrectionView.swift`（`RecordCorrectionView`）。タイトル「記録を訂正」（inline）。`settlement` は `FinanceRules.isSettlementContract(contract)`、契約がなければ真。

初期値：日付は取引の日付 → 精算ポスティングの日付 → `dueDate` の順。金額は `actualAmount ?? expectedAmount`。カテゴリは取引 → 契約 → 先頭の支出カテゴリ。メモは取引のメモ。

| セクション | 要素 | 識別子 |
|---|---|---|
| 1 | 契約名、`DatePicker`（「精算日」／「支払日」） | `correction.date` |
| | 精算型：`LabeledContent("金額")`（変更不可）と注記「分割払い・ローンの金額と、元本・利息の内訳は、ここでは変えられません。金額を変えるには、契約の「残りの条件の変更」または「繰上返済」を使ってください。」 | `correction.amountFixed`、`correction.amountNote` |
| | 単純型：`UnitField(title: "金額", unit: "円")` | `correction.amount` |
| | 単純型または取引がある精算型：`Picker("支出カテゴリ")`、`TextField("メモ")` | `correction.memo` |
| 2 | 反映の注記。精算型「保存すると、これ以降の未確定の予定の支払日が、この日にちに変わります。」、単純型「保存すると、これ以降の未確定の予定の金額と支払日が、この内容に変わります。」 | `correction.reflectNote` |
| 3 | `FinanceRules.revertRefusal(of:to: .pending, in:)` があれば理由文（[09](09-errors-and-messages.md) の `PaymentRevertRefusal`）。なければ「記録を取り消す」（destructive）、精算型は注記「誤って確認した場合に使います。元本・利息の記録と、口座の動きも元に戻り、この回は未確定の予定に戻ります。」 | `correction.revertRefusal`、`correction.revert` |
| 末尾 | 入力の問題（赤字）、エラー（赤字） | `correction.problem` |
| ツールバー | 「キャンセル」、「保存」（`problem != nil` で無効） | `correction.save` |

- `problem`：単純型で金額が `AmountValidator.parse` できないとき「金額は、1円以上の整数で入力してください。」。精算型は常に `nil`。
- 保存：精算型は既存の金額をそのまま渡す。`model.correctRecordedPayment(payment, date:amount:categoryId:memo:)`。
- 取り消し確認：`confirmationDialog("支払いの記録を取り消しますか？")`（タイトル表示）。「未確定に戻す」、`revertStatuses` に `.skipped` があるとき（分割払いでない契約）だけ「スキップにする」（destructive）、「キャンセル」。本文はスキップ可なら履歴と同じ文言、分割払いなら「この回の記録（元本・利息・口座の動き）を消して、未確定の予定に戻します。」
- 成功で閉じる。失敗はフォーム内の赤字。

### 6.5 FinanceContractsView（契約・固定費）

`PersonalKakeibo/Presentation/FinanceContractsView.swift`（`FinanceContractsView`）。タイトル「契約・固定費」。

| 順 | セクション | 内容 | 識別子 |
|---|---|---|---|
| 1 | 絞り込み | `Picker("種類")` セグメント、`ContractFilter.allCases`：すべて／サブスク／分割・借入／保険・その他。値は `model.contractFilter`（ビューモデルに保持） | `contracts.filter` |
| 2 | 合計 | 「契約の合計（月額換算）」、`FinanceRules.monthlyContractTotal(全契約)` を「約¥X」（失敗時「計算できません」）、注記「終了済みを除く契約の予定額を月額換算。変動額を含む概算で、実際の請求額とは異なります。」。ボタン「契約を追加」（ローカルシート）、「分割払いを登録」（ローカルシート） | `contracts.monthlyTotal`、`contracts.addInstallment` |
| 3 | 今月のサブスクリプション | 「未確定 N件・¥X」（`currentMonthSubscriptions`）、ボタン「今月分をまとめて確定」（0件で無効）、注記「予定額を支払日付で家計簿に記帳します。変動額は確定前に支払予定で修正してください。実際の送金は行いません。」 | |
| 4 | 空表示 | 契約が0件なら「契約」セクションに「契約はまだありません。」。絞り込み結果が0件なら「該当する契約はありません。」と、絞り込みに応じたボタン（`.subscription`→「サブスクを追加」ルートシート、`.installmentAndLoan`→「分割払いを登録」ルートシート、`.insuranceAndOther`→「契約を追加」ローカルシート、`.all`→なし） | |
| 5 | 種類別グループ | `ContractKind.allCases` 順（サブスクリプション、保険、その他の固定費、分割払い、ローン）。ヘッダ `label + "（N件）"`。先頭行「月額換算の小計 約¥X」。契約は名前昇順 | |
| 6 | 管理 | `NavigationLink("支払予定を確認")` → `ScheduledPaymentsView`（push）、注記「契約の支払予定と、使用期間へ配分した生活コストは別の金額です。」 | |

`currentMonthSubscriptions`：終了でないサブスク契約の未払い予定のうち、期日が今日の属する月（選択月ではない）にあるもの（`FinanceViewModel.swift`）。

契約行：タップで、`totalPayment != nil` なら `InstallmentDetailView`、それ以外は `ContractEditorView`。表示順：

1. 契約名（headline）
2. 分割払いの要約（`installmentStatus` があるとき）：次の未払い予定があれば「残りN回・次回 日付・金額」。なければ、その契約に `status == .cancelled` の予定があるとき「取消」、ないとき「完了」
3. `kind.label + "・予定 " + 金額 + "／" + interval.count + unit.label`
4. 「比較用月額 約¥X」（計算できたとき）
5. 「残りの元本 X」（`installmentStatus` があるとき）
6. 状態：`.ended` は「終了済み・合計対象外」、`.cancellationPlanned` は「解約予定」

まとめて確定のアラート：タイトル「今月のサブスクをまとめて確定しますか？」、本文「N件・¥Xを記帳します。」、ボタン「支払いを確定」→ `model.recordSubscriptions(payments)`（失敗は `model.error`）、「キャンセル」。

### 6.6 ContractEditorView（契約を追加／契約を編集）

`FinanceContractsView.swift`（`ContractEditorView`）。新規の初期値：種類 `.subscription`、カテゴリは先頭の非アーカイブ支出カテゴリ、金額欄は空、回数欄 `"12"`、開始日・初回支払日は今日。

| セクション | 項目 | 識別子 |
|---|---|---|
| 基本 | `Picker("種類")`（`ContractKind.allCases`） | `contract.kind` |
| | 新規かつサブスクのとき「サービスから選ぶ」→ `SubscriptionServicePickerView` へ push | |
| | `TextField("サービス・契約名")` | `contract.name` |
| | `Picker("支出カテゴリ")`（非アーカイブ支出） | `contract.category` |
| | `TextField("予定支払額")` | `contract.amount` |
| | `Toggle("金額が毎回変わる")` | |
| | サブスクのとき `Toggle("支払日に自動確定")`（変動額なら無効）と注記「定額のみ。アプリ起動・復帰時に、当月の支払日を迎えた未確定分を予定額で記帳します。過去月は自動確定しません。」 | |
| | `Picker("支払元")`：「未指定」＋借入金以外の有効口座 | `contract.paymentAccount` |
| 周期と日付 | `Stepper("間隔 N")` 範囲 1...1200 | `contract.intervalCount` |
| | `Picker("単位")`（日／週／か月／年） | `contract.intervalUnit` |
| | `DatePicker("対象期間の開始")` | `contract.startDate` |
| | `DatePicker("最初の支払日")` | `contract.firstDueDate` |
| | `Toggle("終了日を設定")`＋「終了日」、`Picker("状態")`（利用中／解約予定／終了）、`Toggle("自動更新")`、`Toggle("更新日を設定")`＋「更新日」、`Toggle("解約期限を設定")`＋「解約期限」 | |
| 分割・借入（`.loan`／`.installment`） | 「支払回数」「最終回の金額（任意）」「当初元本（任意）」、`Picker("未払・借入口座")`（「選択」＋負債口座）、`Picker("購入した所有物")`（「関連なし」＋全所有物） | |
| 保険（`.insurance`） | 「保険会社」「商品名」「保険種別」「補償内容」「保険金額（任意）」「免責金額（任意）」、「満期日を設定」＋「満期日」、「解約条件」、「見直し日を設定」＋「見直し日」 | |
| 見直しとメモ | 「必要性」「利用頻度」「メモ」、`Picker("既存の繰り返し収支を置き換える")`（「置き換えない」＋支出の繰り返し収支。表示はメモ、空なら「予定 X」）、注記「関連付けた繰り返し収支は新しい予定と重ならないよう無効化します。記録済み取引は残ります。」 | |

保存の前処理（`ContractEditorView` の保存ボタン）：

1. サブスクでない、または変動額なら `automaticallyRecordPayment = false`。
2. `expectedAmount = AmountValidator.parse(amount)`。
3. トグルが偽の日付は `nil`。`updatedAt = Date()`。
4. 分割・借入：回数は `Int` で 1...10_000 でなければ `FinanceError.invalid`。最終回・元本は空なら `nil`、それ以外は `AmountValidator.parse`。それ以外の種別では `maximumCycles`、`finalAmount`、`principal`、`liabilityAccountId`、`financedAssetId` を `nil`。
5. 保険：保険金額・免責金額は `Int64(text)`（空なら `nil`）。それ以外の種別は `insurance = nil`。
6. `model.saveContract(value)`。成功で閉じる。

サービス選択画面を表示中（`choosingService`）はツールバーを出さない。エラーはフォーム内の赤字と、アラート「保存できませんでした」（「閉じる」）の両方に出る。

### 6.7 SubscriptionQuickView（契約を追加・簡易）

`PersonalKakeibo/Presentation/SubscriptionQuickView.swift`（`SubscriptionQuickView`）。タイトル「契約を追加」（inline）。ルートシートの `.subscription` で開く。

| セクション | 項目 | 識別子 |
|---|---|---|
| 必須 | 「サービスから選ぶ」→ フォーカスを外して push | |
| | `TextField("サービス・契約名")` | `contract.name` |
| | `UnitField(title: "予定支払額", unit: "円")` | `contract.amount` |
| | `Picker("周期")` セグメント：月ごと／年ごと（`QuickSubscription.Cycle`） | `subscription.cycle` |
| | `DatePicker("次の支払日")`、注記「対象期間の開始日は、次の支払日になります。詳細で変更できます。」 | |
| 詳細トグル | ボタン「詳細」＋ `chevron.up/down`、`accessibilityValue` は「開いています」／「閉じています」 | `subscription.detailsToggle` |
| 詳細（開いたとき） | `Picker("支出カテゴリ")` | `contract.category` |
| | `Picker("支払元")`（「未指定」＋借入金以外）、「金額が毎回変わる」、「支払日に自動確定」（変動額なら無効）、「対象期間の開始日を指定」＋「対象期間の開始」、「終了日を設定」＋「終了日」、「更新日を設定」＋「更新日」、「解約期限を設定」＋「解約期限」、「メモ」 | |
| ツールバー | 「キャンセル」、「保存」 | `subscription.save` |

- カテゴリ初期値：`QuickSubscription.defaultCategory(lastUsed: preferences.lastContractCategory, categories:)`。
- フォーカス：初回表示時だけ金額欄にフォーカス。サービス一覧から戻ると金額欄、一覧で「その他・手入力」を選んだときは名前欄にフォーカス。
- 保存：名前が空白のみならエラー「サービス・契約名を入力してください。」。カテゴリ `nil` は `FinanceError.invalid`。`QuickSubscription.makeContract(...)` に詳細項目を上書きし、`automaticallyRecordPayment = recordAutomatically && !isVariable`、開始日指定時は `startOfDay`。`model.saveContract`（最後に使ったカテゴリを端末に保存）。
- エラーはアラート「保存できませんでした」（「閉じる」）だけで表示する。

### 6.8 SubscriptionServicePickerView（サービスを選ぶ）

`PersonalKakeibo/Presentation/SubscriptionServicePickerView.swift`。タイトル「サービスを選ぶ」（inline）。push 表示。

- 先頭セクション：「その他・手入力」→ 手入力フラグを立てて `dismiss()`。
- グループ別セクション（`SubscriptionServiceGroup` の宣言順）：

| グループ | サービス（順） |
|---|---|
| 動画・配信 | Netflix、Disney+、Hulu、U-NEXT、DAZN、YouTube Premium |
| 音楽 | Apple Music、Spotify |
| クラウド | iCloud+、Google One |
| ソフトウェア・AI | Microsoft 365、Adobe Creative Cloud、ChatGPT |
| 会員サービス | Amazonプライム |

- 選択：名前が空白のみ、または同じ名前なら即反映して閉じる。それ以外はアラート「サービス名を置き換えますか？」、本文「「<現在の名前>」を「<サービス名>」に置き換えます。他の入力内容はそのままです。」、ボタン「キャンセル」（cancel）／「置き換える」。
- 名前だけを書き換える。`onDisappear` で手入力なら `onManualEntry()`、その後常に `onClosed()`。

### 6.9 InstallmentRegisterView（分割払いを登録）

`PersonalKakeibo/Presentation/InstallmentViews.swift`（`InstallmentRegisterView`）。タイトル「分割払いを登録」（inline）。初期値：カテゴリは先頭の非アーカイブ支出カテゴリ、支払元は最初の銀行口座／現金、未払口座は最初の負債口座、回数 `"12"`、手数料なし、詳細は閉。

| セクション | 項目 | 識別子 |
|---|---|---|
| 購入 | `TextField("名前（例: パソコン）")` | `installment.name` |
| | `Picker("支出カテゴリ")`（menu） | `installment.category` |
| | `UnitField("購入額（元本）", "円")` | `installment.principal` |
| | `Toggle("手数料・利息あり")` | `installment.hasFee` |
| | オン：`UnitField("支払総額（手数料・利息を含む）", "円")`／オフ：注記「手数料・利息がある場合はオンにして、支払総額を入力してください。」 | `installment.total` |
| | `UnitField("支払回数", "回", prompt: "12")` | `installment.cycles` |
| | `DatePicker("初回支払日")` | |
| | 目安（計算できたとき、headline） | `installment.estimate` |
| | 注記「毎月払いです。各回は円未満を切り捨て、余りは最終回に足します。」 | |
| | 所有物登録オフのとき注記「所有物として登録すると、購入額が使用期間に配分されて実質家計簿に反映されます（詳細で設定）。」 | `installment.assetHint` |
| 支払条件 | 支払元口座がなければボタン「支払元（現金・銀行口座）を追加」→ `QuickAccountView(.payer)`、あれば `Picker("支払元の口座")` | `installment.addPayer` |
| | 負債口座がなければ「未払口座（カード・借入金）を追加」→ `QuickAccountView(.liability)`、あれば `Picker("未払口座")` | `installment.addLiability` |
| | 注記「購入額は未払口座の残高に加わります。購入額は支出に計上せず、手数料・利息だけを支払月の費用にします。」 | |
| 詳細 | ボタン「詳細」、`accessibilityValue` は「開いています」／「閉じています」 | `installment.detailsToggle` |
| 詳細（開） | `DatePicker("購入日")` | |
| | `Toggle("ボーナス月に加算する")` | `installment.useBonus` |
| | オン：`UnitField("ボーナス月ごとの加算額", "円")`、1〜12月のトグル（初期は6月・12月）、注記「選んだ月の支払日に、加算額を足します。支払日は初回支払日と同じ日です。加算額を除いた総額を、毎月の部分として回数で割ります。」 | `installment.bonusAmount` |
| | `Toggle("購入した所有物として登録")` | `installment.registerAsset` |
| | オン：`UnitField("使用予定（年）", "年", prompt "3")`、`UnitField("使用予定（月）", "か月", prompt "0")`、`UnitField("予想残存価値", "円", prompt "0")`、`TextField("所有物の種類")`、目安「実質コストの目安: 毎月 約X × Nか月（購入月から）」 | `installment.usefulYears`、`installment.usefulMonths`、`installment.residual`、`installment.assetKind`、`installment.assetEstimate` |
| | `TextField("メモ")` | `installment.memo` |
| 支払予定（プレビュー、`problem == nil` のとき） | 「N回・合計 X」「1回目 X（元本 P・利息 I）」「最終回 …」「手数料・利息の合計 X」、ボーナスありなら「ボーナス月にN回、Xを加算」 | `installment.preview` |
| 末尾 | 問題（赤字）、エラー（赤字） | `installment.problem` |
| ツールバー | 「キャンセル」、「登録」（`problem != nil` で無効） | `installment.save` |

目安文字列（`estimate`）：

- ボーナスあり：「通常月 X」「ボーナス月 Y」「最終回 Z」を「・」で連結。
- 全回同額：「毎回 X」。
- それ以外：2回なら「1回目 X・最終回 Y」、3回以上なら「1〜(N-1)回目 X・最終回 Y」。

検証（`problem`、上から最初に当たったもの）：

| 条件 | 文言 |
|---|---|
| 名前が空白のみ | 名前を入力してください。 |
| 購入額（と手数料ありなら支払総額）が `AmountValidator.parse` 不可、または回数が `Int` 不可 | 手数料あり：購入額と支払総額は、1円以上の整数で入力してください。／なし：購入額は、1円以上の整数で入力してください。 |
| 回数が 2...1200 外 | 回数は2回以上1,200回以下で入力してください。 |
| 総額 < 購入額 | 支払総額は購入額以上である必要があります。 |
| 総額 < 回数 | 支払総額は回数以上である必要があります。 |
| ボーナス：加算額不正 | ボーナス月の加算額は、1円以上の整数で入力してください。 |
| ボーナス：月が0個 | ボーナス月を1つ以上選んでください。 |
| ボーナス：期間にボーナス月なし | 支払期間にボーナス月が含まれません。 |
| ボーナス：加算合計が溢れる、または「総額 − 加算額×回数 < 回数」 | 加算額が大きすぎます。加算額の合計を引いた毎月の部分が、回数以上になるようにしてください。 |
| 所有物：年・月が非数字 | 使用予定の年と月は、0以上の整数で入力してください。 |
| 所有物：月 > 11 | 使用予定の月は、0〜11で入力してください。 |
| 所有物：年 > 100、または合計月数が 1...1200 外 | 使用予定は、1か月以上1,200か月（100年）以下で入力してください。 |
| 所有物：残存価値が非数字 | 予想残存価値は、0円以上の整数で入力してください。 |
| 所有物：残存価値 > 購入額 | 予想残存価値は、購入額以下で入力してください。 |
| 所有物：種類が100文字超 | 所有物の種類は、100文字以内で入力してください。 |
| 支払元口座なし | 支払元（現金・銀行口座）を追加してください。 |
| 負債口座なし | 未払口座（クレジットカード・借入金）を追加してください。 |
| 口座未選択 | 支払元と未払口座を選んでください。 |

- 空欄の年・月・残存価値は 0 として扱う。手数料なしのとき総額は購入額と同じ。
- 所有物の種類は、編集するまで選択カテゴリ名に追従する。空なら「その他」。
- 問題の原因が詳細内（ボーナスまたは所有物）に変わると、詳細を自動で開く（`.onChange(of: problemInDetails)`）。
- 保存：`FinanceUseCases.InstallmentInput` を作り `model.registerInstallment(input)`。成功で閉じ、失敗はフォーム内の赤字。
- `QuickAccountView` で作った口座 ID を、役割に応じて支払元または未払口座に設定する。

### 6.10 QuickAccountView（支払元を追加／未払口座を追加）

`PersonalKakeibo/Presentation/QuickAccountView.swift`（`QuickAccountRole`、`QuickAccountView`）

| `QuickAccountRole` | raw value | 種類の選択肢（先頭が初期値） | タイトル |
|---|---|---|---|
| `.payer` | `payer` | 銀行口座、現金 | 支払元を追加 |
| `.liability` | `liability` | クレジットカード、借入金 | 未払口座を追加 |

項目：`TextField("口座名")`（`quickAccount.name`）、`Picker("種類")`、注記「残高は0円、開始日は今日で作ります。あとから口座・カード・振替で変更できます。」。ツールバー「キャンセル」、「作成」（前後空白を除いた名前が空なら無効、`quickAccount.create`）。作成は `FinanceAccount(name: trimmed, kind:, openingDate: Date(), openingBalance: 0)` → `model.saveAccount` → `onCreated(id)` → 閉じる。失敗は赤字。

### 6.11 InstallmentDetailView（分割払い）

`InstallmentViews.swift`（`InstallmentDetailView`）。タイトル「分割払い」（inline）、ツールバー「閉じる」。契約または状態が取れなければ「この分割払いは見つかりません。」

| セクション | 内容 | 識別子 |
|---|---|---|
| 内容 | 契約名、「購入額（元本）」「支払総額」、ボーナスありなら「ボーナス月」（例「6月・12月」）と「ボーナス加算額」、終了なら「終了済み」 | `installment.bonusMonths` |
| 残り | 「支払済みの回数」「残りの回数」「残りの支払額」「残りの元本」 | `installment.remainingCount`、`installment.remainingPayment`、`installment.remainingPrincipal` |
| 操作 | ボーナスなし：「残りの条件を変更」（残り0回で無効）／ボーナスあり：注記「ボーナス払いの残りの条件は変更できません。取り消して、登録し直してください。」 | |
| | 「一括で繰上返済」（残り0回または残り元本 ≤ 0 で無効） | |
| | 「取消（未払いの予定をすべて取り消す）」（destructive、残り0回で無効） | |
| | 注記「確認済みの支払は変わりません。支払いの確認は「支払予定」から行います。」 | |
| 支払予定 | 全予定を期日昇順。日付、ラベル、右に `actualAmount ?? expectedAmount` | |

予定のラベル：`.pending`「予定・元本 X・利息 Y」（計画値）、`.recorded`「確認済み・元本 X・利息 Y」（実績）、`.cancelled`「取消済み」、`.skipped`「スキップ」。期日の月がボーナス月なら先頭に「ボーナス月・」。

取消確認：`confirmationDialog("分割払いを取り消しますか？")`（タイトル表示）、「取り消す」（destructive）、「やめる」。本文「未払いのN回分を取り消し、未払口座から残りの元本 X を戻します。確認済みの支払は変わりません。」。実行は `model.cancelInstallment(contractId, date: Date(), expectedPendingCount:, expectedRemainingPrincipal:)`。失敗は一覧内の赤字。

### 6.12 InstallmentActionView（一括で繰上返済／残りの条件を変更）

`InstallmentViews.swift`（`InstallmentAction`、`InstallmentActionView`）。`InstallmentAction.id` は `"prepay"`／`"terms"`。

| アクション | 項目 | 検証（`problem`） |
|---|---|---|
| 繰上返済（セクション「繰上返済」） | 「残りの元本」、`DatePicker("支払日")`、`TextField("手数料（任意）")`（初期 `"0"`）、「支払額」（残り元本＋手数料）、注記「残りの元本は支出に計上せず、手数料だけを支出にします。未払いの予定N回分は取り消されます。」 | 手数料が空なら 0。`Int64` で 0 以上でなければ「手数料は0円以上の整数で入力してください。」 |
| 条件変更（セクション「残りの条件」） | 「残りの元本」、「現在の残りの支払額」（「X・N回」）、「新しい残りの支払総額」、「新しい残りの回数」 | 総額が `parse` 不可または回数が `Int` 不可：「残りの支払総額と回数を入力してください。」／総額 < 残り元本：「残りの支払総額は残りの元本以上である必要があります。」／`InstallmentSchedule.make` 失敗：「回数は1回以上1,200回以下で、残りの支払総額は回数以上にしてください。」 |

条件変更で問題がなければセクション「作り直す予定」：「N回・合計 X」「1回目 X／最終回 Y」、注記「確認済みの支払と残りの元本は変わりません。」

ツールバー「キャンセル」、「実行」（`problem != nil` で無効）→ アラート「実行しますか？」、ボタン「実行」／「やめる」。本文：

- 繰上返済：「<支払額>を支払元の口座から支払い、未払口座から<残り元本>を引きます。手数料は<手数料>です。」
- 条件変更：「未払いのN回分を取り消し、新しい予定に作り直します。」

実行は `model.prepayInstallment(...)` または `model.changeInstallmentTerms(...)`。どちらも表示時点の `remainingCount` と `remainingPrincipal` を期待値として渡す。成功で閉じ、失敗は赤字。

### 6.13 FinanceAssetsView（所有物）

`PersonalKakeibo/Presentation/FinanceAssetsView.swift`（`FinanceAssetsView`、`AssetEditorView`、`RepairEditorView`）。タイトル「所有物」。

| セクション | 内容 |
|---|---|
| 所有物 | 空なら「所有物はまだありません。」。名前昇順。行：名前、`種類 + "・購入 " + 価格 + "・使用予定 Nか月"`、売却済みなら「売却済み」。タップで編集。行内ボタン「修理・維持費を追加」。末尾「所有物を追加」 |
| 修理・維持費 | 日付の新しい順に「所有物名・金額・日付」（所有物がなければ「所有物」） |
| 注記 | 購入・修理・売却の実際の入出金は取引へ関連付けます。使用コストは実質家計簿だけへ配分します。 |

`AssetEditorView`（タイトル「所有物を追加」／「所有物を編集」）。新規初期値：購入価格欄は空、想定売却価格 `"0"`、使用月数 `"60"`。

| セクション | 項目 |
|---|---|
| 所有物 | 「名称」「種類」、`Toggle("中古で購入")`、`DatePicker("購入日")`、「購入価格」「想定売却価格」「想定使用月数」、`Picker("購入時の支出取引")`（「関連付けない」＋支出取引を「日付・金額」） |
| 期限と売却 | 「発売日を設定」＋「発売日」、「保証期限を設定」＋「保証期限」、「サポート終了見込みを設定」＋「サポート終了」、`Toggle("売却済み")`＋「売却日」「実際の売却価格」`Picker("売却時の入金取引")`（収入取引） |
| 末尾 | 「メモ」、エラー |

保存：購入価格・想定売却価格は `Int64` で 0 以上、月数は `Int` で 1...1200。違反は `FinanceError.invalid`。売却済みなら売却価格も `Int64` 0 以上必須。未売却なら売却日・価格・入金取引を `nil`。`model.saveAsset`。エラーは赤字とアラート「保存できませんでした」の両方。

`RepairEditorView`（タイトル「修理・維持費」）：所有物名、「修理・維持費」金額、`DatePicker("日付")`、`Picker("実際の支出取引")`、「メモ」。保存は `AssetRepair(... amount: AmountValidator.parse(amount) ...)` → `model.saveRepair`。エラーは赤字。

### 6.14 RemindersView（リマインダー）

`PersonalKakeibo/Presentation/RemindersView.swift`（`RemindersView`、`PlanEditor`、`RecordPlanView`）。タイトル「リマインダー」、`.refreshable`。

| 順 | セクション | 内容 |
|---|---|---|
| 0 | （先頭） | `model.message`（secondary） |
| 1 | 今日の予算残額 | 日額か月額がある `categoryBudgets`。なければ「設定からジャンル別予算を登録できます。」。各行は `remainingText`（前後改行除去）と「1日の予算 X」または「1日あたりの予算目安 約X」 |
| 2 | 期日を迎えた収支 | `model.pending`（最大200件）。なければ「未記録の予定はありません。」。行：`planTitle`、日付、メモ、ボタン「確認して記録」（`.borderedProminent`）と「今回はスキップ」（`.bordered`）。200件ちょうどなら「古い予定から200件を表示しています。処理すると続きが表示されます。」 |
| 3 | 繰り返しの設定 | 「繰り返し収支を追加」（`plus`）、計画を開始日昇順。行：タイトル、`recurrence.label + "・通知対象"/"・通知なし"`、`"開始日：" + 数値日付`。ボタン「削除」（`xmark.circle`、destructive）、`Toggle("有効")`（変更で `savePlan`） |
| 4 | 処理済み（最新20件） | `occurrences` を `updatedAt` の新しい順に20件。計画タイトル（なければ「繰り返し収支」）、日付、「記録済み」／「スキップ済み」 |
| 5 | （説明） | 「毎日、設定した時刻に予算項目ごとの1日分の予算を通知します。繰り返し収支は別の確認通知を送ります。残額と期日の予定はこの画面で確認できます。」、`NavigationLink("通知時刻を設定")` → `NotificationSettingsView` |

`planTitle`：`"支出・"/"収入・" + カテゴリ名（なければ「不明なジャンル」） + " " + 金額`。

ダイアログ：

| タイトル | ボタン | 本文 | 処理 |
|---|---|---|---|
| 繰り返し収支を削除しますか？ | 「削除」（destructive）、「キャンセル」 | `planTitle + "\n今後の予定と処理済み状態を削除します。記録済みの収支は残ります。"` | `model.deletePlan(id)` → `message = "繰り返し収支を削除しました"` |
| この回の予定をスキップしますか？ | 「スキップ」、「キャンセル」 | なし | `model.skip(due)` |

`PlanEditor`（タイトル「繰り返し収支を追加」／「繰り返し収支を編集」）：`Picker("収支区分")` セグメント（変更でカテゴリを先頭の非アーカイブに）、`TextField("金額（円）")`、セクション「ジャンル」に `CategoryButtons`（同区分の非アーカイブ＋既存のカテゴリ）、アーカイブ済み選択中なら「アーカイブ済みです。有効にする場合は別のジャンルを選んでください。」、`TextField("メモ（1,000文字まで）")`、`DatePicker("開始日")`、`Picker("繰り返し")`（毎日／毎週／毎月）、注記「毎週は開始日の曜日、毎月は開始日の日付で繰り返します。該当日がない月は月末になります。」、`Toggle("有効")`（初期オン）、`Toggle("リマインドする")`（初期オフ）、注記「通知は設定した時刻に毎日まとめて送ります。収支は確認してから記録します。」。「保存」はカテゴリ未選択または金額空で無効。保存は `RecurringPlan(startDate: startOfDay(...))` → `model.savePlan`。エラーは赤字。

`RecordPlanView`（タイトル「確認して記録」）：区分テキスト、`TextField("金額（円）")`、`CategoryButtons`（同区分の非アーカイブ）、`RecordedDatePicker`、`TextField("メモ（1,000文字まで）")`。「保存」は `saving || amount.isEmpty || categoryId == nil` で無効、二重実行防止。`model.record(due, ...)` が成功すると `message = "保存しました（端末保存）" + remainingText`。エラーは赤字。

## 7. 設定タブ

### 7.1 SettingsView（設定）

`PersonalKakeibo/Presentation/SettingsView.swift`（`SettingsView`、`ExportDocument`）。`Form`、タイトル「設定」、`dismissKeyboardOnSwipe()`。

| セクション | 内容 |
|---|---|
| ジャンル | `NavigationLink("ジャンル管理")` → `CategoryView` |
| 予算・通知 | 「ジャンル別の日額・月額予算」→ `BudgetSettingsView`、「通知設定」→ `NotificationSettingsView` |
| 月間予算 | `MonthControl`、`MonthlyBudgetEditor` |
| iCloud | `duplicateWarning` なら「同期による重複を検出しました。最新の値を表示しています。重複データの変更・復元は開発者による確認が必要です。」、`cloudStatus`（初期「iCloudの状態を確認中…」、`.task` で `CloudAccount.description()`）、「未ログイン、容量不足、通信障害により同期が遅れることがあります。保存成功は端末保存を意味します。同期完了は表示していません。」 |
| ファイル | 処理中は `ProgressView("ファイル処理中…")`。「CSVを出力」「JSONバックアップ」、`Toggle("同じIDの内容を上書きする")`、説明「追加では異なる内容の同じIDを拒否します。上書きでも、バックアップにない既存データは保持します。更新前にJSONバックアップを保存してください。」、「JSONを選んで復元プレビュー」。プレビューがあれば「追加 N件・更新 M件」、「確認して復元」（destructive）、「復元をキャンセル」。`model.message`。処理中はセクション全体を無効化 |
| アプリ情報 | 「Personal Kakeibo 1.0」、「個人用・円建て家計簿。集計基準は日本時間です。」 |

| 操作 | 処理 | 成功表示 | 失敗表示 |
|---|---|---|---|
| CSVを出力／JSONバックアップ | `model.exportData(csv:)` → `fileExporter`。既定ファイル名は JSON `kakeibo-backup`、CSV `kakeibo-transactions` | `message = "出力しました"` | `model.error` |
| 復元プレビュー | `fileImporter`（`.json`のみ）→ `model.previewImport(url, overwrite:)`。50 MB（`50 * 1024 * 1024`）超は `StoreError.invalidData` | プレビュー表示 | `preview = nil`、`model.error` |
| 上書きトグル変更 | `preview = nil` | | |
| 確認して復元 | `model.perform { restore(preview) }` | `message = "復元しました（端末保存）"` | `model.error` |

バックアップ形式は [05-persistence-and-backup.md](05-persistence-and-backup.md)。

### 7.2 CategoryView（ジャンル管理）

`SettingsView.swift`（`CategoryView`）。タイトル「ジャンル管理」、ツールバー `EditButton()`、`dismissKeyboardOnSwipe()`。

- セクション「ジャンルを追加」：`Picker("区分")`（支出／収入）、`TextField("名前（40文字まで）")`、「追加」→ `model.perform { addCategory(name, type:) }`、成功で欄を空にする。
- セクション「支出」「収入」：`sortOrder` 昇順。行ボタン `名前 + "（アーカイブ）"`（アーカイブ時）で名前変更アラート、行内「アーカイブ」／「アーカイブ解除」（最小高 44）。`.onMove` で並べ替え → `reorderCategories(ids)`。
- 名前変更アラート：タイトル「ジャンル名を変更」、`TextField("名前")`、「保存」→ `renameCategory`、「キャンセル」。
- 失敗はすべてルートアラート。

### 7.3 BudgetSettingsView（ジャンル別予算）

`PersonalKakeibo/Presentation/BudgetSettingsView.swift`（`BudgetSettingsView`、`CategoryBudgetEditor`）。タイトル「ジャンル別予算」。

- 説明「ジャンルごとに日額・月額の上限を設定します。空欄にして保存すると解除します。予算は毎日・毎月リセットされ、繰り越しません。」
- 非アーカイブの支出カテゴリを `sortOrder` 昇順。行：名前、設定があれば「日額予算 X」「月額予算 X」と今日の `remainingText`、なければ「予算未設定」。タップで編集シート。

`CategoryBudgetEditor`（タイトル `カテゴリ名 + "の予算"`）：「日額予算（円・空欄で解除）」「月額予算（円・空欄で解除）」、`Toggle("リマインドする")`、注記「日額予算を優先し、月額のみの場合は当月の日数で割った1日分の概算を通知します（1円未満切り捨て）。毎日、通知設定の時刻に項目ごとに送ります。残額は収支の保存直後に表示します。」。保存は `model.setCategoryBudget(...)`。エラーは赤字。`reminds` が真なら保存後に通知許可を求める（[08](08-widget-and-notifications.md)）。

### 7.4 NotificationSettingsView（通知設定）

`PersonalKakeibo/Presentation/NotificationSettingsView.swift`。タイトル「通知設定」。`onAppear` で `slots = model.preferences.slots`、`model.updateNotifications()`。

| セクション | 内容 |
|---|---|
| 通知時刻（最大3回） | 3枠それぞれ `Toggle`（ラベル「朝」「昼」「晩」）と `DatePicker("時刻", .hourAndMinute)`（枠が無効なら無効）。「時刻を保存」→ `model.setNotificationSlots(slots)`、成功で「通知時刻を保存しました」（secondary）、失敗は赤字。「7時・12時・18時に戻す」→ 既定値に戻す（保存はしない） |
| 通知の許可 | `model.reminderService.status`、「iOSの通知設定を開く」→ `UIApplication.openNotificationSettingsURLString` |
| （説明） | 「予算で「リマインドする」を選ぶと、毎日この時刻に項目ごとの1日分の予算を通知します。有効な繰り返し収支の確認通知は別にまとめて送ります。時刻は1日最大3枠で、すべてオフにすると停止します。時刻は日本時間です。」「月額予算の日割りはアプリの起動・復帰時に再計算します。アプリを開かずに月をまたぐと、次の起動まで前回の概算額を通知します。保存ごとの残額はアプリ内で表示し、通知を開くと最新の残額と未記録の予定を確認できます。」 |

時刻 DatePicker の内部日付は 2026-01-01 の `hour:minute`（`Month.calendar`）。

## 8. 全画面入力（QuickExpenseView）

`PersonalKakeibo/Presentation/QuickExpenseView.swift`（`QuickExpenseView`）、`QuickExpenseViewModel.swift`（`QuickExpenseViewModel`）。状態機械と保存規則は [08 §3](08-widget-and-notifications.md#3-入力の状態機械widgetentrystate)。

- タイトル「支出を入力」（inline）、ツールバー「閉じる」。準備中「準備中…」。準備失敗は `ContentUnavailableView`「入力画面を開けません」、説明はエラー文、「再試行」。
- 準備：`SharedStore.open(isWidget: false)` で `deviceID` を得て、`QuickExpenseViewModel(store: model.store, deviceID:, defaultCategoryID: 初期支出ジャンル)`。保存と取り消しの後に `model.refresh()`。
- 復帰（`scenePhase == .active`）で `entry.reload()`。

テンキー画面（`mode != .saved`）：

| 要素 | 内容 | 識別子 |
|---|---|---|
| 見出し | 「今日の支出」と当日の月日 | |
| 金額 | `amount + "円"`（空なら `0`）、48pt rounded、`minimumScaleFactor(0.3)`、`accessibilityLabel("入力金額 X円")` | |
| 全消去 | `xmark.circle`、48×56、「金額を全消去」→ `.clear` | |
| 選択ボタン | 「ジャンル」（`categoryName`）、「支払元」（`accountName`）。`accessibilityLabel(title + "：" + value)`。シート「ジャンルを選択」（非アーカイブ支出カテゴリ）、「支払元を選択」（「未指定」＋借入金以外の有効口座）。どちらもツールバー「閉じる」 | |
| テンキー | 4×3 `Grid`、最小高 64。`⌫`→`.backspace`、他は `.digit` | `quick.key.<キー>`（`quick.key.1`〜`quick.key.9`、`quick.key.00`、`quick.key.0`、`quick.key.⌫`） |
| エラー | `entry.error`（赤、footnote） | |
| 登録 | 「支出を登録」（`.borderedProminent`、最小高 60）、`snapshot.canSave` が偽で無効 → `.save` | `quick.save` |

結果画面（`mode == .saved`）：`checkmark.circle.fill`（緑、64pt）、「登録しました」、金額、`カテゴリ名・支払元名`、エラー、「続けて入力」→ `.next`、「取り消す」→ `.undo`。

## 9. アクセシビリティ

### 9.1 識別子一覧

UI テスト（`Tests/UITests/`）が依存する。名前を変えるときはテストも変える。

| 画面 | 識別子 |
|---|---|
| `RegistrationMenu` | `registration.menu`、`registration.menu.subscription`、`registration.menu.installment`、`registration.menu.asset` |
| `MenuView` | `registration.quick.subscription`、`registration.quick.installment`、`registration.quick.asset` |
| `HistoryView` | `history.scheduled`、`history.payment` |
| `EditTransactionView` | `edit.lockedReason`、`edit.openPayments`、`edit.amount`、`edit.memo`、`edit.savings`、`edit.save` |
| `CommitmentCard` | `commitment.budget`、`commitment.setBudget`、`commitment.estimate`、`commitment.unconfirmed`、`commitment.installment`、`commitment.total` |
| `MonthlyBudgetEditor` | `budget.amount`、`budget.save` |
| `ScheduledPaymentsView` | `payment.recorded.<契約名>` |
| `RecordCorrectionView` | `correction.date`、`correction.amountFixed`、`correction.amountNote`、`correction.amount`、`correction.memo`、`correction.reflectNote`、`correction.revertRefusal`、`correction.revert`、`correction.problem`、`correction.save` |
| `FinanceContractsView` | `contracts.filter`、`contracts.monthlyTotal`、`contracts.addInstallment` |
| `ContractEditorView` | `contract.kind`、`contract.name`、`contract.category`、`contract.amount`、`contract.paymentAccount`、`contract.intervalCount`、`contract.intervalUnit`、`contract.startDate`、`contract.firstDueDate` |
| `SubscriptionQuickView` | `contract.name`、`contract.amount`、`contract.category`、`subscription.cycle`、`subscription.detailsToggle`、`subscription.save` |
| `InstallmentRegisterView` | `installment.name`、`installment.category`、`installment.principal`、`installment.hasFee`、`installment.total`、`installment.cycles`、`installment.estimate`、`installment.assetHint`、`installment.addPayer`、`installment.addLiability`、`installment.detailsToggle`、`installment.useBonus`、`installment.bonusAmount`、`installment.registerAsset`、`installment.usefulYears`、`installment.usefulMonths`、`installment.residual`、`installment.assetKind`、`installment.assetEstimate`、`installment.memo`、`installment.preview`、`installment.problem`、`installment.save` |
| `InstallmentDetailView` | `installment.bonusMonths`、`installment.remainingCount`、`installment.remainingPayment`、`installment.remainingPrincipal` |
| `QuickAccountView` | `quickAccount.name`、`quickAccount.create` |
| `QuickExpenseView` | `quick.key.<キー>`、`quick.save` |

識別子のない要素（タブ、ナビゲーションリンク、ダイアログのボタンなど）は、UI テストがラベル文字列で探す。ラベル文言の変更もテストに影響する。

### 9.2 その他の配慮

- Dynamic Type 専用の分岐（`dynamicTypeSize` による切り替え）はコードにない。大きな数値表示は `minimumScaleFactor`（入力 0.5、全画面入力 0.3、結果 0.4 など）と `lineLimit` で縮める。
- タップ領域：月移動と＋メニューは最小 44×44、全消去は 44×44（入力）／48×56（全画面入力）、テンキーは最小高 52／64、行ボタンの多くは最小高 44。
- VoiceOver：テンキーの `⌫`・`00`、全消去、金額表示、月移動にラベル。グラフ（`Chart`）と進捗バーは `.accessibilityHidden(true)` にし、同じ値をテキスト行で出す。結合要素は `.accessibilityElement(children: .combine)`（予算行、合計行、記録済み支払い行）。
- 開閉ボタン「詳細」は `DisclosureGroup` を使わず通常の `Button` にし、`accessibilityValue` で「開いています」／「閉じています」を返す（`SubscriptionQuickView`、`InstallmentRegisterView`）。
- キーボード：フォーム系の画面に `dismissKeyboardOnSwipe()`（§2.2）。
- `Tests/UITests/AccessibilityAuditUITests.swift` は主要タブの監査を行い、Dynamic Type の既知の指摘（`Known(kind: .dynamicType)`）を許容リストにしている。

## 10. 未確定・コードから読めない事項

- iPad 向けの専用レイアウト（`NavigationSplitView` など）はない。`maxWidth`（600／520／568）で幅を制限するだけ。development-specification の「iPadでは画面幅に応じた配置」の具体は読めない。
- `ScheduledPaymentsView` の処理済み行に `ScheduledPaymentStatus.rawValue`（英語）がそのまま出る。意図した表示かどうかはコードから判断できない。
- `AccessibilityAuditUITests` が許容している Dynamic Type 指摘の原因は、テスト内コメントで「原因は未調査」とされている。
- 「アプリ情報」の版表記「Personal Kakeibo 1.0」は固定文字列で、バンドルのバージョンとは連動しない。

## 関連

- [README.md](README.md)
- [01-system-overview.md](01-system-overview.md)
- [02-architecture.md](02-architecture.md)
- [03-domain-model.md](03-domain-model.md)
- [04-business-rules.md](04-business-rules.md)
- [05-persistence-and-backup.md](05-persistence-and-backup.md)
- [06-use-cases.md](06-use-cases.md)
- [08-widget-and-notifications.md](08-widget-and-notifications.md)
- [09-errors-and-messages.md](09-errors-and-messages.md)
- [10-build-test-ci-release.md](10-build-test-ci-release.md)
- [11-traceability.md](11-traceability.md)
