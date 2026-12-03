# 08 Widget と通知

この文書の範囲：Widget 拡張（`PersonalKakeiboWidget/`）、App Intents（`PersonalKakeibo/WidgetSupport/`）、Widget とアプリ全画面入力が共有する入力状態機械（`WidgetEntry*`、`QuickExpense*`）、共有ストアへの書き込み、ディープリンク、ローカル通知（`ReminderService`、`ReminderSlot`）を、コードに基づいて記述する。
画面の見た目と項目は [07-screens-and-navigation.md](07-screens-and-navigation.md)、共有ストアのファイル配置と移行は [05-persistence-and-backup.md](05-persistence-and-backup.md)、エラー文言は [09-errors-and-messages.md](09-errors-and-messages.md) を参照する。
通知まわりの要件は [app-navigation](../../openspec/specs/app-navigation/spec.md)（管理内のリマインダー、通知からリマインダーを直接表示）、Widget の UI テスト方針は [ui-test-automation](../../openspec/specs/ui-test-automation/spec.md) を正とする。

## 1. ターゲット構成

`project.yml`（`targets.KakeiboEntryWidget`、`targets.PersonalKakeibo`）

| 項目 | アプリ `PersonalKakeibo` | 拡張 `KakeiboEntryWidget` |
|---|---|---|
| 種類 | application | app-extension（`NSExtensionPointIdentifier: com.apple.widgetkit-extension`） |
| ソース | `PersonalKakeibo/App`、`Infrastructure`、`Presentation`、`WidgetSupport` | `PersonalKakeiboWidget`、`PersonalKakeibo/WidgetSupport`、`PersonalKakeibo/Infrastructure` |
| Bundle ID | `$(KAKEIBO_BUNDLE_ID)`（既定 `com.example.PersonalKakeibo`） | `$(KAKEIBO_BUNDLE_ID).Widget` |
| 表示名 | 家計簿 | 支出を登録 |
| App Group | `KakeiboAppGroup: $(KAKEIBO_APP_GROUP)`（既定 `group.com.example.PersonalKakeibo.shared`） | 同じ |
| URL スキーム | `CFBundleURLName: quick-entry`、`CFBundleURLSchemes: [personalkakeibo]` | なし |
| その他 | | `APPLICATION_EXTENSION_API_ONLY: YES` |

`Infrastructure`（ストア、`SharedStore`、`WidgetEntryStore`）と `WidgetSupport`（`EntryWidgetIntent`）は両ターゲットに同じソースを入れる。Domain と Application はフレームワークとして両方から参照する。

## 2. Widget の種類

`PersonalKakeiboWidget/KakeiboEntryWidget.swift`（`KakeiboWidgetBundle`、`KakeiboEntryWidget`、`KakeiboInlineEntryWidget`）

| kind | 構成 | 表示名 | 説明 | ファミリー | ビュー |
|---|---|---|---|---|---|
| `KakeiboEntryWidget`（通常ビルド） | `StaticConfiguration`、`EntryWidgetProvider` | 全画面で支出を入力 | タップすると大きなテンキーの入力画面を直接開きます。 | `.systemSmall`、`.systemMedium`、`.systemLarge` | `QuickEntryLauncherView`（タイムラインの内容は使わない） |
| `KakeiboEntryWidget`（`KAKEIBO_INLINE_WIDGET_TESTING` 定義時） | 同上 | Widget内で支出を登録 | なし | `.systemLarge` | `EntryWidgetView` |
| `KakeiboInlineEntryWidget` | 同上 | Widget内で支出を登録 | 以前のテンキーWidget。アプリを開かずに登録します。 | `.systemLarge` | `EntryWidgetView` |

`KAKEIBO_INLINE_WIDGET_TESTING` は UI テスト専用のコンパイル条件で、既存の Widget 枠に製品用のテンキー画面を出すために使う（`docs/validation.md` に記録）。通常ビルドでは定義しない。

### 2.1 ランチャー（QuickEntryLauncherView）

- 全体が `Link(destination: QuickEntryRoute.url)`。さらに `.widgetURL(QuickEntryRoute.url)`。`accessibilityLabel("全画面で支出を入力")`。
- `.systemMedium`：横並びで `square.and.pencil`（44pt、青）、「支出を入力」（title3 bold）、「タップして全画面のテンキーを開く」。
- `.systemSmall`／`.systemLarge`：縦並びで `square.and.pencil`（small 36pt／large 64pt）、「支出を入力」、「全画面で入力」。large だけ「金額・ジャンル・支払元を大きな画面で指定できます。」を加える。
- 背景 `.containerBackground(.fill.tertiary, for: .widget)`。

### 2.2 タイムライン（EntryWidgetProvider）

| メソッド | 動作 |
|---|---|
| `placeholder` | プレビュー用スナップショット（カテゴリ「食費」1件、口座なし） |
| `getSnapshot` | `context.isPreview` ならプレースホルダ、それ以外は MainActor で `load()` |
| `getTimeline` | `load()` の1エントリ、ポリシー `.after(現在 + 900秒)` |
| `load()` | `WidgetEntryRuntime.snapshot()`。失敗時は `snapshot: nil`、`error: error.localizedDescription` |

`EntryWidgetTimeline`：`date`、`snapshot: WidgetEntrySnapshot?`、`error: String?`。

### 2.3 インラインパネル（EntryWidgetView / WidgetEntryPanel）

- `snapshot` がなければ `Label("支出を登録", systemImage: "square.and.pencil")` とエラー文（なければ「データを読み込めませんでした。」）。
- `.environment(\.locale, ja_JP)`、`.environment(\.timeZone, Asia/Tokyo)`、`.privacySensitive()`、パネル全体に `.invalidatableContent()`。
- `mode == .saved` なら結果、`.categories`／`.accounts` なら選択肢、それ以外はテンキーを表示する。`snapshot.error` があれば赤字（3行まで）、`accessibilityLabel("操作できませんでした。" + error)`。

| 画面 | 要素 |
|---|---|
| テンキー | 「支出」、金額 `X円`（`accessibilityLabel("入力金額 X円")`）、全消去 `xmark.circle`（`.clear`、「金額を全消去」）。「ジャンル：<名>」（`.categories`）、「支払元：<名>」（`.accounts`）。4×3 キー（`⌫`→`.backspace`、他→`.digit`、ラベル「1桁削除」「ゼロを2桁入力」）。「今日の支出を登録」（`.save`、`canSave` のときだけ利用可・強調） |
| 選択肢 | 見出し「ジャンルを選択」／「支払元を選択」。1ページ 6件（3行×2列）。支払元は先頭に「未指定」（値は空文字）。ページ数 `max(0, (件数 − 1) / 6) + 1`。表示ページは `min(state.page, maxPage)`。選択肢が0件なら「設定で支出ジャンルを追加してください。」。「前へ」（`page > 0` で利用可）、`"現在/総数"`、「次へ」（`page < maxPage` で利用可）、「入力に戻る」（`.back`） |
| 結果 | `checkmark.circle.fill`（緑）、「登録しました」、金額、`カテゴリ名・支払元名`、「続けて入力」（`.next`、強調）、「取り消す」（`.undo`） |

利用できないボタン：`Button(intent: IgnoreWidgetTapIntent())` に差し替え、灰色表示、`accessibilityValue("利用できません")`、`accessibilityHint("現在この操作は利用できません")`。無効化した `Button` だと WidgetKit のアプリ起動リンクにタップが抜けるため、何もしないインテントでタップを吸収する。

### 2.4 App Intents

`PersonalKakeibo/WidgetSupport/EntryWidgetIntent.swift`

| インテント | タイトル | `openAppWhenRun` | `isDiscoverable` | `authenticationPolicy` | パラメータ | 動作 |
|---|---|---|---|---|---|---|
| `EntryWidgetIntent` | 家計簿Widgetを操作 | `false` | `false` | `.requiresAuthentication` | `action`（操作）、`value`（値）、`sessionID`（入力ID）すべて `String` | `WidgetEntryAction(rawValue:)` と `UUID(uuidString:)` が両方成功したときだけ `WidgetEntryRuntime.perform` を呼ぶ。常に `.result()` |
| `IgnoreWidgetTapIntent` | 利用できない操作 | `false` | `false` | `.alwaysAllowed` | なし | 何もしない |

各ボタンのインテントには、描画時点の `state.sessionID` を埋め込む。古い描画のボタンを押しても、後述の `sessionID` 照合で弾かれる。

## 3. 入力の状態機械（WidgetEntryState）

`PersonalKakeibo/Domain/WidgetEntry.swift`（`WidgetEntryMode`、`WidgetEntryState`、`WidgetEntryAction`）、`PersonalKakeibo/Infrastructure/WidgetEntryStore.swift`（`Store.performWidgetAction`）

Widget のインラインパネルと、アプリの全画面入力（`QuickExpenseView`）は同じ状態を使う。状態は端末ごとに1行で、`ready.json` の `deviceID` をキーにする。このため Widget で途中まで入れた金額は全画面入力に引き継がれ、どちらで登録しても同じ結果（取り消し対象）になる。

### 3.1 状態

| フィールド | 型 | 初期値 | 意味 |
|---|---|---|---|
| `sessionID` | `UUID` | 新規 | 入力1件の ID。登録する取引の `id` になる |
| `amount` | `String` | `""` | 入力中の金額（先頭ゼロなし） |
| `categoryID` | `UUID?` | 引数 | 選択中の支出カテゴリ |
| `accountID` | `UUID?` | `nil` | 選択中の支払元（`nil` は未指定） |
| `mode` | `WidgetEntryMode` | `.keypad` | 画面 |
| `page` | `Int` | `0` | 選択肢のページ |
| `savedTransaction` | `Transaction?` | `nil` | 直前に登録した取引 |
| `savedPosting` | `AccountPosting?` | `nil` | 直前に登録したポスティング |
| `cancelledSessionID` | `UUID?` | `nil` | 取り消した入力の ID |

`WidgetEntryMode`（raw value）：`keypad`、`categories`、`accounts`、`saved`。

`WidgetEntryAction`（raw value）：`digit`、`backspace`、`clear`、`categories`、`accounts`、`selectCategory`、`selectAccount`、`previousPage`、`nextPage`、`back`、`save`、`next`、`undo`。

保存形式：SwiftData モデル `StoredWidgetEntry`（`deviceID: UUID`、`payload: Data` = `WidgetEntryState` の JSON）。`KakeiboSchema` 5.0.0 で追加（`PersonalKakeibo/Infrastructure/StoredModels.swift`）。

### 3.2 初期状態

`Store.widgetState(deviceID:defaultCategoryID:)`、`Store.initializeWidgetState`

- 行があればその状態を返す。
- なければ、非アーカイブの支出カテゴリのうち `defaultCategoryID` に一致するもの、なければ先頭を `categoryID` にした新しい状態を作る。`initializeWidgetState` はこれを保存する。
- 既定カテゴリ：Widget は App Group の `UserDefaults(suiteName: groupID)` の `defaultExpense`、アプリは `DevicePreferences.defaultCategory(for: .expense)`。`SharedStore.reloadWidgets()` が標準 `UserDefaults` の `defaultExpense` を App Group 側へ写す。

### 3.3 操作の共通前提

`performWidgetAction` は1回の `access`（共有ロック内の新しい `ModelContext`）で次を行う。

1. `deviceID` の行が1件でなければ `StoreError.changed`。
2. `state.sessionID != sessionID` なら `StoreError.changed`。
3. `action == .save` かつ `mode == .saved` なら何もせず正常終了（古い登録ボタンの再実行を無害にする）。
4. `mode == .saved` のとき、`.next` と `.undo` 以外は `StoreError.changed`。
5. 操作を適用し、`payload` を書き戻して `beforeSave()`、`context.save()`。失敗時は `context.rollback()` して例外を再送出する。状態・取引・ポスティングは同じ SQLite トランザクションで確定する。

### 3.4 操作表

| 操作 | 前提 | 処理 | 失敗 |
|---|---|---|---|
| `digit` | | `append(value)`：値は `"0"`〜`"9"`、`"00"` のいずれか。`(amount + value)` の先頭ゼロを除いた文字列を新しい金額にする。空でなく `Int64` に収まらない場合は拒否 | `KakeiboError.invalidAmount` |
| `backspace` | | 末尾1文字を削除（空なら何もしない） | |
| `clear` | | `amount = ""` | |
| `categories` | | `mode = .categories`、`page = 0` | |
| `accounts` | | `mode = .accounts`、`page = 0` | |
| `selectCategory` | | 値が UUID で、非アーカイブの支出カテゴリに存在すること。`categoryID` を設定、`mode = .keypad` | `KakeiboError.missingCategory` |
| `selectAccount` | | 値が空なら `accountID = nil`。それ以外は UUID で、非アーカイブかつ借入金以外の口座に存在すること。`mode = .keypad` | `FinanceError.missing` |
| `previousPage` | | `page = max(0, page − 1)` | |
| `nextPage` | | 件数はカテゴリ画面なら非アーカイブ支出カテゴリ数、口座画面なら対象口座数 + 1（未指定の分）。`page = min(max(0, (件数 − 1) / 6), page + 1)` | |
| `back` | | `mode = .keypad`、`page = 0` | |
| `save` | `mode == .keypad`、`categoryID` あり | 下記 §3.5 | `KakeiboError.missingCategory` ほか |
| `next` | `mode == .saved` | `beginNext()`：新しい `sessionID`、`amount = ""`、`mode = .keypad`、`page = 0`、`savedTransaction`／`savedPosting` を `nil` | `StoreError.changed` |
| `undo` | `mode == .saved` | 下記 §3.6 | `StoreError.changed`／`StoreError.conflict` |

`categoryID`、`accountID` は `next` と `undo` で引き継ぐ。

### 3.5 登録（save）

1. 取引を作る：`id = state.sessionID`、`type = .expense`、`amount = AmountValidator.parse(state.amount)`、`categoryId = state.categoryID`、`occurredAt = createdAt = updatedAt = now`。メモなし、節約可能フラグなし。
2. `AmountValidator.validate(transaction, category:)`（カテゴリの存在、区分一致、非アーカイブ）。
3. 同じ `id` の取引が既にあれば `StoreError.conflict`。
4. `accountID` があれば、非アーカイブかつ借入金以外の口座であること（違反は `FinanceError.missing`）。`AccountPosting(accountId:, eventId: transaction.id, kind: .transaction, date: now, amount:)` を追加する。`amount` はクレジットカードなら `+金額`（未払いが増える）、それ以外は `−金額`。`state.savedPosting` に保持。
5. `StoredTransaction` を挿入し、`FinanceState` を書き戻す。
6. `savedTransaction = transaction`、`mode = .saved`。

日付は常に操作時刻（`now`）。Widget と全画面入力では日付・メモ・節約可能フラグを指定できない。

### 3.6 取り消し（undo）

1. `savedTransaction` があり、保存中の同じ `id` の取引と完全一致すること（アプリで編集されていたら `StoreError.changed`）。
2. その取引を参照する支払予定・返金・所有物（購入／売却）・修理がないこと（あれば `StoreError.conflict`）。
3. 取引を `eventId` とするポスティングが `savedPosting`（なければ空）と完全一致すること（違えば `StoreError.changed`）。
4. ポスティング、取引行（1件でなければ `StoreError.conflict`）、節約可能フラグ行を削除し、`FinanceState` を書き戻す。
5. `cancelledSessionID = sessionID`、`beginNext(keepingAmount: true)`：金額を残したまま新しい入力に戻る。

失敗時はロールバックするので、結果画面とポスティングはそのまま残る。

### 3.7 スナップショットと保存可否

`PersonalKakeibo/Infrastructure/SharedStore.swift`（`WidgetEntrySnapshot`）

| プロパティ | 規則 |
|---|---|
| `categories` | 非アーカイブの支出カテゴリ（ストアの順） |
| `accounts` | 非アーカイブかつ借入金以外の口座を（名前, id 文字列）昇順 |
| `categoryName` | 一致するカテゴリ名、なければ「ジャンルを選択」 |
| `accountName` | `accountID == nil` なら「未指定」、一致しなければ「支払元を選び直す」 |
| `canSave` | `AmountValidator.parse(amount)` が成功し、`categoryID` が `categories` にあり、`accountID` が `nil` か `accounts` にある |

### 3.8 Widget からの実行とエラー表示

`SharedStore.swift`（`WidgetEntryRuntime`）

- `perform(action:value:sessionID:)`：`SharedStore.open(isWidget: true)` → `WidgetEntryUseCases.perform`。成功したら共有ディレクトリの `widget-error.json` を削除する。失敗したら `{ "sessionID": <UUID>, "message": <localizedDescription> }` を `widget-error.json` に原子的に書く。
- `snapshot()`：状態・カテゴリ・口座を読み、`widget-error.json` の `sessionID` が現在の `state.sessionID` と一致するときだけ `error` に載せる。入力が次へ進むと古いエラーは出なくなる。
- `SharedStore.open(isWidget: true)` は `ready.json` がなければ `SharedStoreError.needsPreparation`（アプリを一度開くまで Widget は使えない）。

### 3.9 アプリ全画面入力の扱い

`PersonalKakeibo/Presentation/QuickExpenseViewModel.swift`（`QuickExpenseViewModel`）

| 契機 | 処理 |
|---|---|
| 初期化 | `initializeWidgetState`。`mode == .saved` なら `.next` を実行して新しい入力を始める（未登録の下書きは残す）。続けて `reload()`、`SharedStore.reloadWidgets()` |
| `reload()` | `mode` が `.categories`／`.accounts` なら `.back` を実行して `.keypad` に戻す。スナップショットを作り直す |
| `perform(action, value)` | `WidgetEntryUseCases.perform` → `reload()`、`error = nil`、`reloadWidgets()`。`.save` と `.undo` のあとは `onCommit()`（`model.refresh()`）。失敗時は `reload()` を試みてから `error = localizedDescription` |
| 復帰 | `QuickExpenseView` が `scenePhase == .active` で `reload()` |

全画面入力のカテゴリ・口座の選択はアプリ内シートで行い、Widget のページ送りは使わない（[07 §8](07-screens-and-navigation.md#8-全画面入力quickexpenseview)）。

### 3.10 状態遷移図

```mermaid
stateDiagram-v2
    [*] --> keypad
    keypad --> keypad: digit / backspace / clear
    keypad --> categories: categories
    keypad --> accounts: accounts
    categories --> categories: previousPage / nextPage
    accounts --> accounts: previousPage / nextPage
    categories --> keypad: selectCategory / back
    accounts --> keypad: selectAccount / back
    keypad --> saved: save（取引とポスティングを確定）
    saved --> saved: save（古いボタン、無視）
    saved --> keypad: next（新しい sessionID、金額クリア）
    saved --> keypad: undo（取引削除、新しい sessionID、金額保持）
```

## 4. ディープリンクと全画面入力（QuickEntryRoute）

`PersonalKakeibo/Domain/QuickEntryRoute.swift`（`QuickEntryRoute`）、`PersonalKakeibo/App/PersonalKakeiboApp.swift`（`.onOpenURL`）

- URL：`personalkakeibo://quick-entry`。
- `matches(url)` が真になる条件（すべて満たす）：scheme が小文字化して `personalkakeibo`、host が小文字化して `quick-entry`、path が空か `/`、query・fragment・user・password・port がすべて `nil`。
- 一致したらアプリは新しいトークンで `QuickExpenseView` を `fullScreenCover` 表示する。閉じたら `model.refresh()`。一致しない URL は無視する。
- 発行元はランチャー Widget（`Link` と `widgetURL`）のみ。

## 5. Widget の更新契機

`SharedStore.reloadWidgets()`

- Info.plist に `KakeiboAppGroup` がないビルドでは何もしない。
- 標準 `UserDefaults` の `defaultExpense` を App Group の `UserDefaults` に写す。
- `WidgetCenter.shared.reloadTimelines(ofKind:)` を `KakeiboEntryWidget` と `KakeiboInlineEntryWidget` に対して呼ぶ。

呼び出し元：`KakeiboViewModel.refresh()`（成功時）、`DevicePreferences.setDefault`（標準 `UserDefaults` のときだけ。UI テストの分離設定では呼ばない）、`QuickExpenseViewModel` の初期化と各操作。

Widget 側の書き込みはアプリ内の `NSPersistentStoreRemoteChange` 通知で `store.didChange` → `refresh()` を起こす（`Store.init`）。アプリ復帰時の `refresh()` も反映の契機になる。

## 6. 通知（リマインダー）

### 6.1 構成要素

| 要素 | 定義 | 役割 |
|---|---|---|
| `ReminderScheduling` | `PersonalKakeibo/Infrastructure/ReminderService.swift` | `status`、`onOpen`、`requestPermission()`、`update(messages:slots:)` のプロトコル |
| `ReminderService` | 同上 | `UNUserNotificationCenter` の実装。`center.delegate = self` |
| `ReminderMessage` | 同上 | `id`、`title`、`body` |
| `ReminderSlot` | `PersonalKakeibo/Domain/ReminderSlot.swift` | 1日の通知時刻枠 |
| `DevicePreferences.slots` | `PersonalKakeibo/Infrastructure/DevicePreferences.swift` | 時刻枠の保存 |
| `KakeiboViewModel.notificationMessages(date:)` | `PersonalKakeibo/Presentation/KakeiboViewModel.swift` | 通知内容の生成 |

`ReminderService` は `AppDelegate` のプロパティとして起動直後に作られ、`KakeiboViewModel` に渡される。

### 6.2 時刻枠（ReminderSlot）

| フィールド | 型 | 範囲 |
|---|---|---|
| `id` | `Int` | 0、1、2 |
| `hour` | `Int` | 0...23 |
| `minute` | `Int` | 0...59（既定 0） |
| `isEnabled` | `Bool` | 既定 `true` |

既定値 `ReminderSlot.defaults`：`id 0 = 7:00`、`id 1 = 12:00`、`id 2 = 18:00`、すべて有効。画面ラベルは順に「朝」「昼」「晩」。

`validate(slots)` が真になる条件：件数 ≤ 3、`id` が重複しない、各 `id`・`hour`・`minute` が範囲内、有効な枠の `hour * 60 + minute` が重複しない。

保存（`DevicePreferences`）：

- キー `reminderSlots`（標準 `UserDefaults`、端末ローカル）に `[ReminderSlot]` の JSON。
- 読み込み時、デコードでき `validate` が真で件数がちょうど3なら採用、それ以外は既定値。
- `setSlots`：件数が3でない、または `validate` が偽なら `StoreError.conflict`。
- 画面からの保存は `KakeiboViewModel.setNotificationSlots`：`validate` が偽なら `NotificationSettingsError.duplicateTime`、成功後に `requestNotifications()`。

### 6.3 通知内容の生成

`KakeiboViewModel.notificationMessages(date:)`。生成順に並べる。

| 種類 | 対象条件 | `id` | タイトル | 本文 |
|---|---|---|---|---|
| ジャンル別予算 | 非アーカイブの支出カテゴリ（`sortOrder` 昇順、同値は id 文字列順）で、`CategoryBudget.reminds` が真、かつ `Planning.dailyEstimate` が値を返すもの | `budget.<カテゴリUUID>` | `<カテゴリ名>の予算` | 日額予算あり：`1日の予算は<金額>です。`／月額のみ：`1日あたりの予算目安は約<金額>です。` |
| 繰り返し収支 | `reminds` かつ `isEnabled` で、カテゴリが非アーカイブの計画が1件以上 | `plans` | 繰り返し収支の確認 | 未記録の繰り返し収支を確認しましょう。 |
| 契約の解約期限 | `status != .ended` で、`cancellationDeadline` が今日〜今日+30日（両端含む） | `contract.cancel.<契約UUID>` | 契約の解約期限 | `<契約名>の期限を確認してください。` |
| 契約の更新予定 | 上が当たらず、`renewalDate` が今日〜今日+30日 | `contract.renew.<契約UUID>` | 契約の更新予定 | `<契約名>の更新日を確認してください。` |

- `Planning.dailyEstimate`：日額予算があればその値。月額のみなら `月額 / その月の日数`（整数除算で切り捨て）。対応外の日付なら `nil`（`PersonalKakeibo/Domain/Planning.swift`）。
- 金額表記は `yen()`（例 `1,234円`）。
- 本文は予約時点の値で固定する。日割り額は `refresh()` のたびに再計算して予約し直すので、アプリを開かずに月をまたぐと前月の日数で計算した額が届く（`NotificationSettingsView` の説明文と一致）。
- 「今日」は `Month.calendar`（Asia/Tokyo）の当日0時。

### 6.4 予約の更新（reconcile）

`ReminderService.update(messages:slots:)` は前回の更新タスクの完了を待ってから `reconcile` を実行する（直列化）。

1. `notificationSettings()` を取得し、`status` を更新する（§6.6）。許可済みとみなすのは `.authorized` と `.provisional`。
2. 保留中の通知要求のうち、識別子が `kakeibo.daily.` または `kakeibo.reminder.` で始まるものをすべて削除する。
3. 許可がない、メッセージが空、または `validate(slots)` が偽なら終了（通知なし）。
4. `メッセージ数 × 有効な枠数 + 手順2で削除しなかった保留中の要求の数（otherCount）` が 64 を超えるなら、`status` に上限超過を設定して終了（一部だけ予約することはしない）。
5. 各メッセージ × 各有効枠について `UNNotificationRequest` を追加する。
   - 識別子：`kakeibo.reminder.<message.id>.<slot.id>`
   - 内容：`title`、`body`、`sound = .default`
   - トリガー：`UNCalendarNotificationTrigger(dateMatching: {calendar: Month.calendar, timeZone: Asia/Tokyo, hour, minute}, repeats: true)`（毎日）
6. 途中で失敗したら、この回に追加した識別子をすべて削除し、`status` に失敗を設定する。

`kakeibo.daily.` 接頭辞は削除対象としてだけ残っており、新規予約には使わない。

### 6.5 更新と許可要求の契機

| 呼び出し | 契機 | 処理 |
|---|---|---|
| `updateNotifications()` | `refresh()` のたび（起動、復帰、データ変更、月移動）、`NotificationSettingsView.onAppear` | 許可を求めずに予約を作り直す |
| `requestNotifications()` | `setCategoryBudget`（`reminds` が真のとき）、`savePlan`（`reminds && isEnabled` のとき）、`setNotificationSlots`、`saveContract`、`recordSubscriptions`、`registerInstallment`、`cancelInstallment`、`prepayInstallment`、`changeInstallmentTerms` | 通知対象が1件以上あり、有効な枠が1つ以上あるときだけ `requestPermission()` を待ってから `updateNotifications()`。それ以外は `updateNotifications()` のみ |

`requestPermission()`：`requestAuthorization(options: [.alert, .sound, .badge])`。例外時だけ `status` を設定する。拒否されても例外にはならず、次の `reconcile` で状態が更新される。

### 6.6 状態文言（ReminderService.status）

| 状況 | 文言 |
|---|---|
| 初期値 | 通知の状態を確認中… |
| 許可（authorized／provisional） | 通知は許可されています |
| 未決定（notDetermined） | 通知を有効にすると許可を確認します |
| その他（denied 等） | 通知は許可されていません。iOSの設定で変更できます。 |
| 予約数が上限超過 | 通知の予約数が上限を超えています。通知対象の項目または時刻枠を減らしてください。 |
| 予約失敗 | `通知の予約に失敗しました：` + エラー文 |
| 許可要求の例外 | `通知を有効にできませんでした：` + エラー文 |

`status` は `NotificationSettingsView` の「通知の許可」セクションに表示する。

### 6.7 通知の受信と画面遷移

| デリゲート | 動作 |
|---|---|
| `willPresent` | 前面でも `[.banner, .sound]` で表示する |
| `didReceive` | `onOpen` があれば即呼ぶ。なければ `pendingOpen = true` にしておき、後から `onOpen` が設定された時点で MainActor で1回だけ呼ぶ |

`KakeiboViewModel.init` が `reminderService.onOpen = { openReminders() }` を設定する。`openReminders()` は管理タブ（tag 3）に切り替え、`managementPath = [.reminders]` にして `refresh()` する。通知の種類（予算／繰り返し／契約）にかかわらず遷移先は同じ。

### 6.8 リモート通知

`AppDelegate.application(_:didFinishLaunchingWithOptions:)` は Info.plist に `KakeiboCloudContainer` があるときだけ `registerForRemoteNotifications()` を呼ぶ。CloudKit 同期の変更通知用で、ユーザー向けの通知は送らない。`KakeiboCloudContainer` は `scripts/configure_cloud.py` が設定する（[10-build-test-ci-release.md](10-build-test-ci-release.md)）。

## 7. 未確定・コードから読めない事項

- `kakeibo.daily.` 接頭辞の通知を作っていた過去の実装は、現行コードにない。削除処理だけが残る理由（旧版からの移行）はコードから推定するのみ。
- Widget の `EntryWidgetIntent` が `.requiresAuthentication` のとき、ロック中の端末で押したときの具体的な挙動（認証要求の表示）は OS 側の仕様で、コードからは読めない。
- タイムライン更新間隔 900 秒は、実際の更新頻度を保証しない（WidgetKit の予算に依存）。
- 通知の上限 64 件は iOS の保留通知数の上限を前提にしている。根拠はコード中のコメント「Reserve all requested items or report the capacity issue」以外にない。
- 64 件判定の `otherCount` は「`kakeibo.daily.`／`kakeibo.reminder.` 以外の保留要求の数」で、このアプリが他の識別子で予約する通知は現行コードにない。

## 関連

- [README.md](README.md)
- [01-system-overview.md](01-system-overview.md)
- [02-architecture.md](02-architecture.md)
- [03-domain-model.md](03-domain-model.md)
- [04-business-rules.md](04-business-rules.md)
- [05-persistence-and-backup.md](05-persistence-and-backup.md)
- [06-use-cases.md](06-use-cases.md)
- [07-screens-and-navigation.md](07-screens-and-navigation.md)
- [09-errors-and-messages.md](09-errors-and-messages.md)
- [10-build-test-ci-release.md](10-build-test-ci-release.md)
- [11-traceability.md](11-traceability.md)
