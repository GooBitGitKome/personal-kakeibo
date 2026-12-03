# 01 システム概要

## この文書の範囲

Personal Kakeibo（表示名「家計簿」）の目的、対象範囲、対応プラットフォーム、機能一覧、対象外の事項、用語を定義する。
詳細な規則・データ形式・画面は各兄弟文書に委ね、ここでは「何を作るか」の全体像と、機能から OpenSpec の要件・主要コードへの対応だけを示す。
事実の出典はリポジトリのコードと設定ファイルで、[README](../../README.md)・[開発仕様](../development-specification.md)・[CHANGELOG](../../CHANGELOG.md) は補助的に参照する。

## 1. 目的

- 個人が日々の収入・支出を少ない操作で記録し、月別の実収支と、契約・所有物を含めた「実質生活コスト」を把握するための iOS / iPadOS アプリ。
- 単一利用者・単一通貨（円）。サーバーを持たず、データは端末内の SwiftData ストア（App Group の共有領域）に保存する。iCloud（CloudKit Private Database）同期は、実在の識別子を設定した構成でだけ有効になる（[02 アーキテクチャ](02-architecture.md) の「CloudKit 構成」）。
- 開発の流れと記録の方針は [ADR 0003](../decisions/0003-release-and-development-workflow.md) と [CONTRIBUTING](../../CONTRIBUTING.md)。リリース済みの範囲は [CHANGELOG](../../CHANGELOG.md) だけに書く。

## 2. 現在の版と状態

| 項目 | 値 | 出典 |
|---|---|---|
| 最新タグ | `v0.3.0`（ボーナス払い、2026-11-28）。ほかに `v0.1.0`、`v0.2.0` | `git tag`、[CHANGELOG](../../CHANGELOG.md) |
| 未リリースの変更 | `[Unreleased]` 節に、登録の入口、簡易登録、ホームのカード、単位表示、アクセントカラー、記録の訂正、履歴の契約の支払い、分割払いのカテゴリ・所有物 | [CHANGELOG](../../CHANGELOG.md) |
| アプリの表示バージョン | `CFBundleShortVersionString` = `1.0`、`CFBundleVersion` = `1`（タグと連動していない） | `PersonalKakeibo/App/Info.plist` |
| DB スキーマ | `KakeiboSchema`（`Schema.Version(5,0,0)`）。履歴は V1〜V4 | `PersonalKakeibo/Infrastructure/StoredModels.swift`（`KakeiboSchema`、`KakeiboMigrationPlan`） |
| JSON バックアップ | 書き出しは `schemaVersion` 6、読み込みは 1〜6 | `PersonalKakeibo/Infrastructure/BackupFormat.swift`（`BackupFile.schemaVersion`、`BackupFormat.decode`） |
| 検証状態 | タグは「検証した範囲だけを示す基準点」で、署名付き配布・実機・CloudKit の検証済みを意味しない | [CONTRIBUTING](../../CONTRIBUTING.md)、[検証記録](../validation.md) |

## 3. プラットフォームと実行環境

| 項目 | 値 | 出典 |
|---|---|---|
| OS | iOS / iPadOS 17.0 以上 | `project.yml`（`options.deploymentTarget.iOS: '17.0'`）、`Package.swift`（`.iOS(.v17)`） |
| パッケージのテスト用プラットフォーム | macOS 14 以上（`swift test` を Mac で実行するため） | `Package.swift`（`platforms`） |
| デバイスファミリー | iPhone と iPad（`TARGETED_DEVICE_FAMILY: '1,2'`）。アプリと Widget の両方 | `project.yml`（`PersonalKakeibo`、`KakeiboEntryWidget`） |
| 画面の向き | iPhone: 縦・横左・横右（逆さ縦なし）。iPad: 4方向すべて | `project.yml`（`INFOPLIST_KEY_UISupportedInterfaceOrientations_iPhone` / `_iPad`） |
| 言語 | UI 文字列は日本語をコードに直書き。ローカライズ資源（`.strings`、`.xcstrings`）はない。`developmentRegion` は `en` | `PersonalKakeibo.xcodeproj/project.pbxproj`、ソース全体 |
| ロケール・暦 | ルートで `\.locale` = `ja_JP`、`\.timeZone` = `Asia/Tokyo` を強制。集計の暦は `Calendar(identifier: .gregorian)` + `Asia/Tokyo`。端末のタイムゾーンに依存しない | `PersonalKakeibo/App/PersonalKakeiboApp.swift`（`PersonalKakeiboApp.body`）、`PersonalKakeibo/Domain/Month.swift`（`Month.calendar`） |
| 通貨 | 円のみ。金額は `Int64`、表示は `yen(_:)`（3桁区切り + 「円」） | `PersonalKakeibo/Domain/Models.swift`（`Transaction.amount`）、`PersonalKakeibo/Presentation/KakeiboViewModel.swift`（`yen`） |
| 主要フレームワーク | SwiftUI、SwiftData、Swift Charts、WidgetKit、AppIntents、UserNotifications、CloudKit（状態確認のみ） | 各ファイルの `import` |
| 表示名 | アプリ「家計簿」、Widget 拡張「支出を登録」 | `project.yml`（`INFOPLIST_KEY_CFBundleDisplayName`） |

## 4. 機能一覧

OpenSpec の能力（capability）がある機能は要件をそこに持つ。能力がない機能は、要件の出発点が [開発仕様](../development-specification.md) と README で、挙動の定義は兄弟文書にある。

### 4.1 OpenSpec の能力がある機能

| 機能 | OpenSpec 能力 | 主なコード |
|---|---|---|
| 5タブの画面構成、管理画面への入口、通知から管理のリマインダーへ移動 | [app-navigation](../../openspec/specs/app-navigation/spec.md) | `PersonalKakeibo/Presentation/ContentView.swift`（`ContentView`）、`PersonalKakeibo/Presentation/FinanceHubView.swift`（`MenuView`）、`PersonalKakeibo/Presentation/KakeiboViewModel.swift`（`selectedTab`、`managementPath`、`openReminders`、`ManagementDestination`） |
| 初回案内「新しい家計簿を始める」 | [fresh-start](../../openspec/specs/fresh-start/spec.md) | `ContentView.swift`（`FreshStartView`）、`KakeiboViewModel.swift`（`shouldShowWelcome`、`completeWelcome`）、`PersonalKakeibo/Infrastructure/DevicePreferences.swift`（`hasCompletedWelcome`） |
| 登録の入口（管理の「すぐ登録」、ホームと管理の「＋」）、契約一覧の種類の絞り込み | [registration-entry-points](../../openspec/specs/registration-entry-points/spec.md) | `FinanceHubView.swift`（`RegistrationMenu`、`MenuView`）、`KakeiboViewModel.swift`（`RegistrationRoute`、`registration`、`contractFilter`）、`PersonalKakeibo/Domain/ContractFilter.swift`、`PersonalKakeibo/Presentation/FinanceContractsView.swift` |
| 分割払いの登録・残額表示・取消・一括繰上返済・残りの条件の変更 | [installment-payments](../../openspec/specs/installment-payments/spec.md) | `PersonalKakeibo/Domain/InstallmentSchedule.swift`、`PersonalKakeibo/Domain/InstallmentPlan.swift`、`PersonalKakeibo/Application/FinanceUseCases.swift`（`registerInstallment`、`cancelInstallment`、`prepayInstallment`、`changeInstallmentTerms`）、`PersonalKakeibo/Presentation/InstallmentViews.swift`、`PersonalKakeibo/Presentation/QuickAccountView.swift` |
| ボーナス払い（併用払い） | [bonus-payments](../../openspec/specs/bonus-payments/spec.md) | `PersonalKakeibo/Domain/BonusSchedule.swift`、`FinanceUseCases.swift`（`InstallmentInput.BonusInput`）、`InstallmentViews.swift` |
| サブスクの簡易登録（4項目＋詳細） | [subscription-quick-registration](../../openspec/specs/subscription-quick-registration/spec.md) | `PersonalKakeibo/Domain/QuickSubscription.swift`、`PersonalKakeibo/Presentation/SubscriptionQuickView.swift`、`DevicePreferences.swift`（`lastContractCategory`） |
| サブスクのサービス名候補（14件） | [subscription-service-selection](../../openspec/specs/subscription-service-selection/spec.md) | `PersonalKakeibo/Presentation/SubscriptionServicePickerView.swift` |
| ホームの「今月の予算と固定的な支払い」カード | [monthly-commitment-overview](../../openspec/specs/monthly-commitment-overview/spec.md) | `PersonalKakeibo/Domain/CommitmentOverview.swift`、`PersonalKakeibo/Presentation/CommitmentCard.swift`、`PersonalKakeibo/Presentation/MonthlyBudgetEditor.swift` |
| 数値入力欄の項目名と単位 | [number-field-units](../../openspec/specs/number-field-units/spec.md) | `PersonalKakeibo/Presentation/UnitField.swift` |
| 確定した支払いの記録の訂正・取り消し | [recorded-payment-corrections](../../openspec/specs/recorded-payment-corrections/spec.md) | `PersonalKakeibo/Domain/RecordLink.swift`、`PersonalKakeibo/Domain/PaymentRevert.swift`、`PersonalKakeibo/Application/RecordedPaymentUseCases.swift`、`PersonalKakeibo/Presentation/RecordCorrectionView.swift`、`PersonalKakeibo/Infrastructure/Store.swift`（`revertRecordedPayment`） |
| 履歴に契約の支払い（未確定の予定と記録済みの分割払い・ローン）を表示 | [history-contract-payments](../../openspec/specs/history-contract-payments/spec.md) | `PersonalKakeibo/Domain/HistoryPayments.swift`、`ContentView.swift`（`HistoryView`） |
| 旧 LifeCost 取込の撤去と保存済みデータの保持 | [legacy-import-retirement](../../openspec/specs/legacy-import-retirement/spec.md) | `PersonalKakeibo/Domain/LifeCostPayments.swift`、`LocalPackages/LifeCostIntegration/`、`PersonalKakeibo/Infrastructure/BackupFormat.swift` |
| UI テストのシナリオ起動と CI 実行 | [ui-test-automation](../../openspec/specs/ui-test-automation/spec.md) | `PersonalKakeibo/Infrastructure/UITestScenario.swift`、`Tests/UITests/`、`.github/workflows/ci.yml` |
| 開発・リリースの記録と追跡 | [repository-release-workflow](../../openspec/specs/repository-release-workflow/spec.md) | `CONTRIBUTING.md`、`.github/`、`docs/validation.md`、`CHANGELOG.md` |

### 4.2 OpenSpec の能力がない機能（v0.1.0 以前からある機能）

| 機能 | 主なコード | 詳細 |
|---|---|---|
| 収支の入力（テンキー、ジャンル3列、初期ジャンル、節約可能フラグ、支払元） | `ContentView.swift`（`EntryView`）、`PersonalKakeibo/Presentation/EntryControls.swift`、`KakeiboViewModel.swift`（`save`、`appendAmount`） | [04](04-business-rules.md)、[07](07-screens-and-navigation.md) |
| 履歴の閲覧・編集・確認付き削除、ジャンル・節約可能の絞り込み | `ContentView.swift`（`HistoryView`、`EditTransactionView`）、`PersonalKakeibo/Application/TransactionUseCases.swift` | [06](06-use-cases.md)、[07](07-screens-and-navigation.md) |
| ホーム（実家計簿／実質家計簿の切替、月別集計、12か月推移、口座残高） | `ContentView.swift`（`AnalyticsView`、`HomeMode`）、`PersonalKakeibo/Domain/Calculations.swift`（`MonthlySummary`）、`PersonalKakeibo/Domain/FinanceRules.swift`（`effectiveMonth`） | [04](04-business-rules.md) |
| ジャンル管理（追加・名称変更・並べ替え・アーカイブ）、初期ジャンル9件 | `PersonalKakeibo/Presentation/SettingsView.swift`（`CategoryView`）、`PersonalKakeibo/Application/SettingsUseCases.swift`、`Store.swift`（`seed`） | [03](03-domain-model.md) |
| 月間予算、ジャンル別の日額・月額予算と残額表示 | `SettingsUseCases.swift`（`setBudget`）、`PersonalKakeibo/Presentation/BudgetSettingsView.swift`、`PersonalKakeibo/Domain/Planning.swift`（`CategoryBudget`、`Planning.remaining`） | [04](04-business-rules.md) |
| リマインダー（毎日・毎週・毎月の繰り返し収支）と通知（最大3枠） | `PersonalKakeibo/Presentation/RemindersView.swift`、`PersonalKakeibo/Application/PlanningUseCases.swift`、`PersonalKakeibo/Infrastructure/ReminderService.swift`、`PersonalKakeibo/Domain/ReminderSlot.swift` | [08](08-widget-and-notifications.md) |
| 口座・カード・振替・カード引落・返金（統合家計簿） | `FinanceHubView.swift`（`FinanceAccountsView`、`ScheduledPaymentsView`）、`FinanceUseCases.swift`（`transfer`、`settleCard`、`refund`） | [04](04-business-rules.md) |
| 契約（サブスク・保険・その他の固定費・ローン）、支払予定、一括確定・自動確定 | `FinanceContractsView.swift`、`FinanceUseCases.swift`（`saveContract`、`recordPayment`、`recordSubscriptions`、`recordAutomaticSubscriptions`） | [04](04-business-rules.md)、[06](06-use-cases.md) |
| 所有物・修理費と使用月への費用配分 | `PersonalKakeibo/Presentation/FinanceAssetsView.swift`、`PersonalKakeibo/Domain/AssetCostEstimate.swift`、`FinanceRules.swift`（`allocatedYen`） | [04](04-business-rules.md) |
| CSV 出力、JSON バックアップ、復元プレビューと適用 | `SettingsView.swift`（`ExportDocument`）、`BackupFormat.swift`、`KakeiboViewModel.swift`（`exportData`、`previewImport`、`restore`） | [05](05-persistence-and-backup.md) |
| ホーム画面 Widget（全画面入力の起動、Widget 内入力）と URL `personalkakeibo://quick-entry` | `PersonalKakeiboWidget/KakeiboEntryWidget.swift`、`PersonalKakeibo/WidgetSupport/EntryWidgetIntent.swift`、`PersonalKakeibo/Presentation/QuickExpenseView.swift`、`PersonalKakeibo/Domain/QuickEntryRoute.swift` | [08](08-widget-and-notifications.md) |
| iCloud 状態の表示、同期由来の論理重複の警告 | `PersonalKakeibo/Infrastructure/CloudAccount.swift`、`SettingsView.swift`、`Store.swift`（`hasLogicalDuplicates`、`displaySnapshot`） | [05](05-persistence-and-backup.md) |

## 5. 対象外（非目標）

コードに実装がなく、README・CHANGELOG・開発仕様で対象外と明記されている事項。

| 区分 | 対象外の事項 | 出典 |
|---|---|---|
| 全般 | Web・Android、独自サーバー、独自会員登録、広告、課金、外部解析 SDK、銀行・カード明細連携、AI 家計アドバイス、家族共有 | [開発仕様 §1](../development-specification.md) |
| 全般 | カメラ・OCR（`TransactionSource.receipt` の値はあるが入力経路はない） | [開発仕様 §1](../development-specification.md)、`PersonalKakeibo/Domain/Models.swift`（`TransactionSource`） |
| 全般 | 実際の送金・引落の実行（一括確定・自動確定は記帳だけ） | README「統合家計簿」 |
| 全般 | Apple の「リマインダー」アプリとの連携 | README「入力・予算・リマインダー」 |
| 分割払い | 一部の繰上返済、年率からの計算、カード会社ごとの分割払いの扱い、予定のスキップ・個別金額編集 | README「分割払い」、[CHANGELOG 0.2.0](../../CHANGELOG.md) |
| ボーナス払い | ボーナス一括払い（1回払い）、月ごとに異なる加算額、割合での入力、ボーナス払いの「残りの条件の変更」 | README「ボーナス払い」、[CHANGELOG 0.3.0](../../CHANGELOG.md) |
| 自動確定 | アプリ終了中の定刻実行、過去月の自動記帳 | README「統合家計簿」 |
| 旧 LifeCost | 旧 LifeCost の JSON・共有ファイルを読み込む画面と自動案内、旧 App Group の自動取込 | README、[legacy-import-retirement](../../openspec/specs/legacy-import-retirement/spec.md) |
| 配布 | 署名付き配布・App Store 提出（タグ・CI は配布を意味しない） | [CONTRIBUTING](../../CONTRIBUTING.md)、[ADR 0003](../decisions/0003-release-and-development-workflow.md) |

## 6. 用語集

UI の文言とコード上の識別子の対応。コードの識別子は `PersonalKakeibo/Domain/` の型が基準。

| 用語（UI） | 意味 | コード上の識別子 |
|---|---|---|
| 取引・収支 | 1件の収入または支出の記録 | `Transaction`、`TransactionType`（`income` / `expense`） |
| ジャンル（設定・入力画面）／カテゴリ（契約・分割払いの画面） | 収支の分類。収入用と支出用がある | `Category`（`type`、`sortOrder`、`isArchived`） |
| 初期ジャンル | 入力画面の起動時に選ばれるジャンル。長押しで設定し、星で表示。端末ごとの設定 | `DevicePreferences.defaultExpense` / `defaultIncome`（UserDefaults キー `defaultExpense` / `defaultIncome`） |
| 節約可能 | 取引ごとのフラグ。履歴で絞り込める | `Transaction.isSavingsEligible` |
| 月間予算 | 月ごとの支出予算（1件／月） | `Budget`（`monthKey` = `YYYY-MM`） |
| ジャンル別予算（日額・月額） | ジャンルごとの1日・1か月の上限 | `CategoryBudget`（`dailyAmount`、`monthlyAmount`、`reminds`） |
| リマインダー・繰り返し収支 | 毎日・毎週・毎月の収支予定と、その回の記録・スキップ | `RecurringPlan`、`Recurrence`（`daily` / `weekly` / `monthly`）、`PlanOccurrence`、`OccurrenceStatus`（`recorded` / `skipped`）、`DuePlan` |
| 通知の時刻枠 | 1日最大3回の通知時刻（初期 7:00・12:00・18:00） | `ReminderSlot`、`DevicePreferences.slots` |
| 実家計簿 | 利用日基準の実際の収支。ホームの表示モード | `HomeMode.real`、`MonthlySummary` |
| 実質家計簿・実質生活コスト | 契約の費用を対象月へ、所有物の購入費・修理費を使用月へ配分した月別コスト。分割払い・ローンは利息だけを費用にする | `HomeMode.effective`、`EffectiveMonth`、`FinanceRules.effectiveMonth` |
| 統合家計簿 | 口座・契約・所有物を含めた家計データ全体 | `FinanceState` |
| 口座・カード | 現金・銀行口座・クレジットカード・借入金 | `FinanceAccount`、`AccountKind`（`cash`「現金」/ `bank`「銀行口座」/ `creditCard`「クレジットカード」/ `loan`「借入金」） |
| 支払元・入金先 | 取引に結び付ける口座 | `KakeiboViewModel.selectedAccountId`、`AccountPosting`（`kind == .transaction`） |
| 未払口座 | 分割払いの元本を残高として持つ負債口座（借入金またはカード） | `AccountKind.isLiability`、`FinanceUseCases.InstallmentInput.liabilityAccountId` |
| 開始日・開始残高 | 口座の残高計算の起点。開始日前の取引は残高に含めない | `FinanceAccount.openingDate`、`openingBalance` |
| 振替 | 口座間の資金移動。収支に計上しない | `PostingKind.transfer`、`FinanceUseCases.transfer` |
| カード引落 | カード未払額を銀行口座から支払う記録 | `PostingKind.cardSettlement`、`FinanceUseCases.settleCard` |
| 精算・精算日 | 分割払い・ローンの1回分の支払いを口座へ反映すること（元本は未払口座を減らし、利息は支出の取引） | `PostingKind.loanSettlement`、`ScheduledPayment.settlementEventId` |
| 返金 | 元の支出に紐付く払い戻し。返金月の支出を減らす | `FinanceRefund`（`originalTransactionId`）、`PostingKind.refund` |
| 契約・固定費 | サブスク・保険・その他の固定費・分割払い・ローン | `FinanceContract`、`ContractKind`（`subscription`「サブスクリプション」/ `insurance`「保険」/ `fixedCost`「その他の固定費」/ `installment`「分割払い」/ `loan`「ローン」） |
| 契約の状態 | 利用中・解約予定・終了 | `ContractStatus`（`active` / `cancellationPlanned` / `ended`） |
| 支払周期 | 任意の日・週・月・年数 | `BillingInterval`（`count` 1〜1200、`unit`: `BillingUnit` `day`/`week`/`month`/`year`） |
| 月額換算 | 周期をそろえた比較用の概算 | `BillingInterval.monthlyEquivalent` |
| 支払予定・未確定 | 契約から生成される各回の支払い。「未確定」は `pending` | `ScheduledPayment`、`ScheduledPaymentStatus`（`pending` / `recorded` / `skipped` / `cancelled`） |
| 支払いを確認・確定 | 予定を実額で記帳し `recorded` にする | `FinanceUseCases.recordPayment` |
| 今月分をまとめて確定 | 当月の未確定サブスクの一括記帳 | `FinanceUseCases.recordSubscriptions`、`KakeiboViewModel.currentMonthSubscriptions` |
| 支払日に自動確定 | 起動・復帰・再読込時に当月の到来済み予定を記帳 | `FinanceContract.automaticallyRecordPayment`（`Bool?`）、`FinanceUseCases.recordAutomaticSubscriptions` |
| 処理済み | 記録済み・スキップ済みの支払予定の一覧（最新20件） | `FinanceHubView.swift`（`ScheduledPaymentsView`） |
| 未確定に戻す／スキップにする | 記録済みの支払いの取り消し先 | `BackupRepository.revertRecordedPayment(id:to:)`（`.pending` / `.skipped`）、`PaymentRevertRefusal` |
| 分割払い | 購入額（元本）・支払総額・回数から全回の予定を作る契約 | `ContractKind.installment`、`FinanceContract.totalPayment`、`InstallmentSchedule`、`InstallmentStatus` |
| 購入額（元本）・支払総額・手数料・利息 | 支払総額 − 購入額 = 手数料・利息 | `InstallmentInput.principal`、`totalPayment`、`ScheduledPayment.plannedPrincipal` / `plannedInterest` / `principalAmount` / `interestAmount` |
| 取消・一括の繰上返済・残りの条件の変更 | 分割払いの計画への操作 | `FinanceUseCases.cancelInstallment`、`prepayInstallment`、`changeInstallmentTerms`、`InstallmentAction` |
| ボーナス払い（併用払い）・ボーナス月・加算額 | ボーナス月の回に加算額を足す分割払い | `FinanceContract.bonusMonths`、`bonusAmount`、`BonusSchedule`、`InstallmentInput.BonusInput` |
| 所有物 | 購入した物。購入費・修理費を使用期間へ配分する | `OwnedAsset`（`purchasePrice`、`expectedResidual`、`category`） |
| 修理費・修理・維持費 | 所有物に紐付く費用 | `AssetRepair` |
| 使用予定・予想残存価値 | 所有物の配分期間と残存価値 | `FinanceUseCases.InstallmentInput.AssetInput`（`usefulMonths`、`expectedResidual`）、`AssetCostEstimate` |
| すぐ登録・「＋」メニュー | サブスク・分割払い・所有物の登録画面を開く入口 | `RegistrationRoute`（`subscription` / `installment` / `asset`）、`RegistrationMenu` |
| 管理 | 口座・支払予定・契約・所有物・リマインダーの入口（タブ） | `ManagementDestination`（`accounts` / `payments` / `contracts` / `assets` / `reminders`） |
| 種類の絞り込み | 契約一覧の絞り込み | `ContractFilter`（`all`「すべて」/ `subscription`「サブスク」/ `installmentAndLoan`「分割・借入」/ `insuranceAndOther`「保険・その他」） |
| 今月の予算と固定的な支払い | ホーム先頭のカード | `CommitmentOverview`、`CommitmentCard` |
| 全画面で支出を入力／Widget内で支出を登録 | 2種類の Widget | Widget kind `KakeiboEntryWidget` / `KakeiboInlineEntryWidget` |
| 端末保存 | 保存成功は端末内の保存成功を意味し、同期完了を意味しない（メッセージ「保存しました（端末保存）」） | `KakeiboViewModel.save` |
| 旧 LifeCost・取込履歴 | 以前の別アプリから取り込んだ支払予定。読込機能は撤去済みで、データは保持 | `ImportedPayment`、`ImportedPaymentStatus`、`LifeCostSetting`、`TransactionSource.lifecost`、`LifeCostIntegration.PaymentRecord` |

## 7. 開発仕様との差分

[開発仕様](../development-specification.md)（Version 2.1 Draft）は初回版の基準で、現在のコードは次の点で異なる。

| 開発仕様の記述 | 現在のコード |
|---|---|
| 共通ナビゲーションは入力・履歴・集計・設定の4画面 | 入力・履歴・ホーム・管理・設定の5タブ（`ContentView`）。「集計」は「ホーム」（`AnalyticsView`）に統合 |
| MVP は CloudKit Private Database で同期する | 標準構成は端末内保存。CloudKit は `scripts/configure_cloud.py` で生成する構成だけ（[02](02-architecture.md)） |
| JSON の初版 `schemaVersion` は 1 | 現在の書き出しは 6 |
| モデルは Transaction・Category・Budget | 加えて CategoryBudget、RecurringPlan、PlanOccurrence、FinanceState（口座・契約・支払予定・所有物ほか）、ImportedPayment、LifeCostSetting、Widget の入力状態 |
| 起動直後は支出入力（AC01） | 記録のない端末では初回案内を表示し、案内を終えた後は入力タブ（`selectedTab = 0`） |

## 未確定・コードから読めない事項

- 正式な Bundle ID・Team ID・CloudKit Container ID。コード上は仮値 `com.example.PersonalKakeibo` と `group.com.example.PersonalKakeibo.shared`（`project.yml`）。
- アプリの表示バージョンの更新方法。CONTRIBUTING は「`project.yml` を更新」と書くが、`project.yml` に `MARKETING_VERSION` はなく、`Info.plist` に `1.0` / `1` が直書きされている。
- v0.4.0（簡易登録の高速化）・v1.0.0 の範囲は計画だけで、OpenSpec の変更としては定義されていない（[CONTRIBUTING](../../CONTRIBUTING.md) のバージョン計画）。
- `LocalPackages/LifeCostCore`（`LifeCostDomain`）はどのターゲットからも参照されていない。残す理由はコードから読めない。

## 関連

- [README（この文書群の入口）](README.md)
- [02 アーキテクチャ](02-architecture.md)
- [03 ドメインモデル](03-domain-model.md)
- [04 業務規則](04-business-rules.md)
- [05 永続化とバックアップ](05-persistence-and-backup.md)
- [06 ユースケース](06-use-cases.md)
- [07 画面と画面遷移](07-screens-and-navigation.md)
- [08 Widget と通知](08-widget-and-notifications.md)
- [09 エラーとメッセージ](09-errors-and-messages.md)
- [10 ビルド・テスト・CI・リリース](10-build-test-ci-release.md)
- [11 トレーサビリティ](11-traceability.md)
