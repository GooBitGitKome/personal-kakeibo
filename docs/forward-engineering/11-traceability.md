# 11. 要件トレーサビリティ

この文書の範囲: `openspec/specs/*/spec.md` の全要件（14 機能・89 件）について、実装の場所、検証するテスト、実機確認の手順、由来（Issue・PR・OpenSpec の変更）を対応付ける。要件の本文は書かない。本文は各行のリンク先の原本を読む。
基準は `main` の `9ada034`（2026-12-03）。未マージの PR #52・#54 は含まない。対応が読み切れないものは「要確認」、テストがないものは「テストなし」と書く。

## 読み方

| 列 | 内容 |
|---|---|
| 要件 | 原本の `### Requirement:` の見出しそのまま。原本へのリンク。【置換済み】【矛盾】は[既知の欠落と食い違い](#既知の欠落と食い違い)を参照 |
| 実装 | 主な定義の場所。`パス`（`型・関数`） |
| 単体テスト | `Tests/PersonalKakeiboDomainTests` または `Tests/PersistenceTests` の `クラス.メソッド`。所在は[テストクラスの所在](#テストクラスの所在) |
| UI テスト | `Tests/UITests` の `クラス.メソッド`。（CI 外）は CI で実行しないクラス |
| 実機確認 | [`docs/device-validation.md`](../device-validation.md) の節と手順の番号 |
| 由来 | Issue・PR の番号と OpenSpec の変更名。一覧は[由来の一覧](#由来の一覧) |

Issue・PR の番号は `https://github.com/GooBitGitKome/personal-kakeibo` のもの。

### テストクラスの所在

| ディレクトリ | クラス |
|---|---|
| `Tests/PersonalKakeiboDomainTests/` | `AssetCostEstimateTests`、`BonusRulesTests`、`BonusScheduleTests`、`CommitmentOverviewTests`、`ContractFilterTests`、`DomainTests`、`FinanceRulesTests`、`HistoryPaymentsTests`、`InstallmentRulesTests`、`InstallmentScheduleTests`、`PaymentRevertTests`、`PlanningTests`、`QuickSubscriptionTests`、`RecordLinkTests` |
| `Tests/PersistenceTests/` | `BonusBackupTests`、`BonusUseCaseTests`、`FreshStartTests`、`InstallmentBackupTests`、`InstallmentUseCaseTests`、`IntegratedFinanceTests`、`LastContractCategoryTests`、`LegacyRetentionTests`、`PersistenceTests`、`PlanningPersistenceTests`、`QuickExpenseTests`、`RecordedPaymentTests`、`SavingsTests`、`UITestScenarioTests`、`WidgetEntryTests` |
| `Tests/UITests/`（CI で実行） | `AccessibilityAuditUITests`、`FreshStartNavigationUITests`、`HistoryPaymentsUITests`、`HomeCommitmentUITests`、`InstallmentRegistrationUITests`、`RecordedPaymentUITests`、`RegistrationEntryUITests`、`SubscriptionQuickUITests`、`SubscriptionServiceSelectionUITests` |
| `Tests/UITests/`（CI 外） | `PersistentLaunchUITests`、`QuickExpenseUITests`、`WidgetRegistrationUITests`、`InlineWidgetDisabledButtonsUITests`（`.github/workflows/ci.yml` のコメントと `Tests/UITests/README.md`） |

## 由来の一覧

| OpenSpec の変更（`openspec/changes/archive/`） | 対象の機能 | Issue | 実装 PR | アーカイブ PR | リリース |
|---|---|---|---|---|---|
| `2026-11-28-stabilize-release-workflow` | repository-release-workflow | なし（履歴の作り直し前の旧 PR #2〜#4 は Issue #2〜#4 として記録） | `v0.1.0` 前のコミット（`6f6d7d3`〜`5dfca63`）と旧 PR #3 | 旧 PR #4（`e36d543`） | `v0.1.0` |
| `2026-11-28-add-installment-payments` | installment-payments | #5 | #14 | #18 | `v0.2.0` |
| `2026-11-28-add-bonus-payments` | bonus-payments | #6 | #15 | #18 | `v0.3.0`（リリース PR #17） |
| `2026-11-29-add-subscription-service-picker` | subscription-service-selection | なし | `v0.1.0` 以前（[検証記録](../validation.md) の 2026-10-26） | #26 | `v0.1.0` |
| `2026-11-29-fresh-start-menu-and-product-readiness` | app-navigation、fresh-start、legacy-import-retirement | なし | `v0.1.0` 以前 | #26 | `v0.1.0` |
| `2026-11-29-separate-management-settings-entry` | app-navigation | なし | `v0.1.0` 以前 | #26 | `v0.1.0` |
| `2026-11-29-make-settings-tab-and-clarify-management` | app-navigation | なし | `v0.1.0` 以前 | #26 | `v0.1.0` |
| `2026-11-30-unify-registration-entry` | app-navigation（MODIFIED）、registration-entry-points | #20 | #28（#27 は閉鎖） | #30 | Unreleased |
| `2026-11-30-simplify-installment-registration` | installment-payments | #21 | #29 | #37 | Unreleased |
| `2026-11-30-quick-subscription-registration` | subscription-quick-registration | #22 | #31 | #37 | Unreleased |
| `2026-11-30-home-commitment-overview` | monthly-commitment-overview | #23 | #34 | #37 | Unreleased |
| `2026-11-30-show-number-field-units` | number-field-units | #32 | #33 | #37 | Unreleased |
| `2026-12-01-add-ui-test-ci` | repository-release-workflow（MODIFIED・ADDED）、ui-test-automation | #19（シャード分割は #35） | #24（シャード分割は #36） | #39（`main` の保護の記録は #30） | Unreleased |
| `2026-12-03-correct-recorded-subscription-payments` | recorded-payment-corrections | #40、#48、#49 | #46（計画の #42 は閉鎖） | #50 | Unreleased |
| `2026-12-03-show-contract-payments-in-history` | history-contract-payments | #41 | #47 | #50 | Unreleased |
| `2026-12-03-elevate-installment-category-and-asset` | installment-payments（MODIFIED・ADDED） | #43 | #45（計画の #44 は閉鎖） | #50 | Unreleased |

`v0.1.0` 以前の変更は、Issue を持たない。実装は履歴の作り直し（[ADR 0004](../decisions/0004-team-id-and-published-history.md)）より前で、PR 番号もない。

## app-navigation

原本: [`openspec/specs/app-navigation/spec.md`](../../openspec/specs/app-navigation/spec.md)。この機能の要件は互いに矛盾する（[app-navigation の矛盾](#app-navigation-の矛盾)）。現行のコードは「設定を含む5つの主要タブ」と「管理内のリマインダー」に従う。

| 要件 | 実装 | 単体テスト | UI テスト | 実機確認 | 由来 |
|---|---|---|---|---|---|
| [独立したメニュータブ](../../openspec/specs/app-navigation/spec.md#requirement-独立したメニュータブ) 【置換済み】 | 「メニュー」タブは存在しない。第4タブ「管理」が後継: `PersonalKakeibo/Presentation/ContentView.swift`（`ContentView` の `TabView`、tag 3）、`PersonalKakeibo/Presentation/FinanceHubView.swift`（`MenuView`） | テストなし | 「管理」タブとして `FreshStartNavigationUITests.testWelcomeActionsAndManagementNavigation`（各タブから管理へ移る） | [初回入口と管理](../device-validation.md#初回入口と管理) 4 | fresh-start-menu-and-product-readiness（Issue なし） |
| [資産と契約の管理入口](../../openspec/specs/app-navigation/spec.md#requirement-資産と契約の管理入口) | `FinanceHubView.swift`（`MenuView` の「サブスク・分割払い・保険」「所有物・修理費」）、`FinanceContractsView.swift`（`FinanceContractsView`）、`FinanceAssetsView.swift`（`FinanceAssetsView`）、`SettingsView.swift`（`SettingsView` に契約・所有物の入口なし） | テストなし | `FreshStartNavigationUITests.testSavedEditorsAndHome`（管理から契約・所有物を追加、ホームに「サブスク・分割払い・保険」がない）、`FreshStartNavigationUITests.testWelcomeActionsAndManagementNavigation` | [初回入口と管理](../device-validation.md#初回入口と管理) 4、6 | fresh-start-menu-and-product-readiness（Issue なし） |
| [関連管理項目と設定への移動](../../openspec/specs/app-navigation/spec.md#requirement-関連管理項目と設定への移動) 【一部矛盾】 | `MenuView`（「口座・カード・振替」「支払予定」）、`ContentView`（`ManagementDestination` の遷移、設定は tag 4 のタブ）、`ContentView.swift`（`AnalyticsView` の `toolbar` は `RegistrationMenu` だけ） | テストなし | `FreshStartNavigationUITests.testWelcomeActionsAndManagementNavigation`（各項目から戻ると管理）、`FreshStartNavigationUITests.testSavedEditorsAndHome`（ホームの集計・口座・予定・期限）、`RegistrationEntryUITests.testPlusMenuOnHomeOpensTheEditorInPlace` | [初回入口と管理](../device-validation.md#初回入口と管理) 4、6 | fresh-start-menu-and-product-readiness、unify-registration-entry で MODIFIED（#20） |
| [設定を含む5つの主要タブ](../../openspec/specs/app-navigation/spec.md#requirement-設定を含む5つの主要タブ) | `ContentView`（`TabView` の tag 0〜4: 入力・履歴・ホーム・管理・設定）、`MenuView`（歯車なし） | テストなし | `FreshStartNavigationUITests.testWelcomeActionsAndManagementNavigation`（タブ 5 個、「設定」あり、管理のナビゲーションバーに「設定」なし） | [初回入口と管理](../device-validation.md#初回入口と管理) 4、5 | make-settings-tab-and-clarify-management（Issue なし） |
| [管理内のリマインダー](../../openspec/specs/app-navigation/spec.md#requirement-管理内のリマインダー) | `MenuView`（「予定と通知」の「リマインダー」）、`ContentView`（`.reminders` → `RemindersView`）、`PersonalKakeibo/Presentation/RemindersView.swift`（`RemindersView`） | テストなし | `FreshStartNavigationUITests.testWelcomeActionsAndManagementNavigation`（リマインダーを開いて管理へ戻る） | [初回入口と管理](../device-validation.md#初回入口と管理) 4 | make-settings-tab-and-clarify-management（Issue なし） |
| [通知からリマインダーを直接表示](../../openspec/specs/app-navigation/spec.md#requirement-通知からリマインダーを直接表示) | `PersonalKakeibo/Presentation/KakeiboViewModel.swift`（`openReminders`: `selectedTab = 3`、`managementPath = [.reminders]`）、`PersonalKakeibo/Infrastructure/ReminderService.swift`（`onOpen`、`userNotificationCenter(_:didReceive:)`）、`PersonalKakeibo/App/PersonalKakeiboApp.swift`（`AppDelegate.reminders`） | `PlanningPersistenceTests.testNotificationTargetsSlotsAndOpeningManagedReminders` | テストなし | [初回入口と管理](../device-validation.md#初回入口と管理) 5、[追加機能と保存時終了の確認](../device-validation.md#追加機能と保存時終了の確認) 8 | make-settings-tab-and-clarify-management（Issue なし） |
| [初回作成経路の維持](../../openspec/specs/app-navigation/spec.md#requirement-初回作成経路の維持) | `ContentView`（`FreshStartView` の各操作は `completeWelcome()` と `registration` の設定だけ。`.sheet(item: $model.registration)`）、`KakeiboViewModel.swift`（`RegistrationRoute`） | テストなし | `FreshStartNavigationUITests.testWelcomeActionsAndManagementNavigation`（キャンセル後に「入力」が選択）、`RegistrationEntryUITests.testWelcomeInstallmentOpensTheEditorAndDoesNotSwitchTabs` | [初回入口と管理](../device-validation.md#初回入口と管理) 3、9 | make-settings-tab-and-clarify-management、unify-registration-entry で MODIFIED（#20） |
| [独立した管理タブ](../../openspec/specs/app-navigation/spec.md#requirement-独立した管理タブ) 【矛盾】 | タイトル「管理」は `MenuView`（`navigationTitle("管理")`）。タブは「リマインダー」ではなく「設定」を持つ（`ContentView`） | テストなし | `FreshStartNavigationUITests.testWelcomeActionsAndManagementNavigation` は「リマインダー」タブがないことを確かめる（要件の本文と逆） | [初回入口と管理](../device-validation.md#初回入口と管理) 4 | separate-management-settings-entry（Issue なし）、unify-registration-entry で MODIFIED（#20） |
| [管理一覧と設定入口の分離](../../openspec/specs/app-navigation/spec.md#requirement-管理一覧と設定入口の分離) 【矛盾】 | 管理一覧は「すぐ登録」3 項目と 5 つの遷移（口座・カード・振替、支払予定、サブスク・分割払い・保険、所有物・修理費、リマインダー）。右上は歯車ではなく `RegistrationMenu`（`MenuView` の `toolbar`） | テストなし | `FreshStartNavigationUITests.testWelcomeActionsAndManagementNavigation` は歯車（「設定」ボタン）がないことを確かめる（要件の本文と逆） | [初回入口と管理](../device-validation.md#初回入口と管理) 4、5 | separate-management-settings-entry（Issue なし）、unify-registration-entry で MODIFIED（#20） |
| [設定ボタンの操作性](../../openspec/specs/app-navigation/spec.md#requirement-設定ボタンの操作性) 【矛盾】 | 実装なし（歯車ボタンがない）。44pt 以上の操作領域は、同じ位置の `RegistrationMenu`（`frame(minWidth: 44, minHeight: 44)`、`accessibilityLabel("登録")`）にある | テストなし | テストなし（歯車の寸法を確かめるテストは現行の `Tests/UITests` にない） | なし | separate-management-settings-entry（Issue なし） |

## bonus-payments

原本: [`openspec/specs/bonus-payments/spec.md`](../../openspec/specs/bonus-payments/spec.md)。由来はすべて add-bonus-payments（Issue #6、PR #15、`v0.3.0`）。実機確認の専用の節はない（[検証記録](../validation.md#ボーナス払い6の検証2026-11-28) では画面は未検証）。

| 要件 | 実装 | 単体テスト | UI テスト | 実機確認 | 由来 |
|---|---|---|---|---|---|
| [ボーナス月への加算を指定した登録](../../openspec/specs/bonus-payments/spec.md#requirement-ボーナス月への加算を指定した登録) | `PersonalKakeibo/Application/FinanceUseCases.swift`（`InstallmentInput.BonusInput`、`registerInstallment`）、`PersonalKakeibo/Presentation/InstallmentViews.swift`（`InstallmentRegisterView` の `useBonus`・`bonusMonths`・`bonusAmount`、`bonusProblem`）、`PersonalKakeibo/Domain/IntegratedFinance.swift`（`FinanceContract.bonusMonths`・`bonusAmount`） | `BonusRulesTests.testBonusPlanIsValidAndReported`、`BonusRulesTests.testRejectsInconsistentBonusFields`、`BonusUseCaseTests.testRegistrationBuildsTheBonusScheduleAndBooksOnlyTheLiability`、`BonusUseCaseTests.testInvalidBonusInputSavesNothing` | テストなし（`InstallmentRegistrationUITests.testDetailsAreFoldedByDefaultAndOpenWithTheButton` はトグルの存在だけ） | なし（[分割払いの簡易登録（#21）](../device-validation.md#分割払いの簡易登録21) 4 で詳細のボーナス月の入力だけ） | #6、PR #15 |
| [期間に含まれるボーナス月と総額の検査](../../openspec/specs/bonus-payments/spec.md#requirement-期間に含まれるボーナス月と総額の検査) | `PersonalKakeibo/Domain/BonusSchedule.swift`（`BonusSchedule.amounts`・`make` の検査）、`InstallmentViews.swift`（`bonusProblem`: 「支払期間にボーナス月が含まれません。」「加算額が大きすぎます。…」） | `BonusScheduleTests.testRejectsInvalidBonusInput`、`BonusScheduleTests.testSplitRejectsInvalidAmounts`、`BonusUseCaseTests.testInvalidBonusInputSavesNothing` | テストなし | なし | #6、PR #15 |
| [ボーナス払いの支払予定の金額](../../openspec/specs/bonus-payments/spec.md#requirement-ボーナス払いの支払予定の金額) | `BonusSchedule.swift`（`bonusFlags`、`amounts`、`make`）、`PersonalKakeibo/Domain/InstallmentSchedule.swift`（`split`、`proportionalShare`）、`IntegratedFinance.swift`（`BillingInterval.date(from:index:)`） | `BonusScheduleTests.testJuneAndDecemberExample`、`BonusScheduleTests.testLastPaymentInABonusMonthGetsRemainderAndBonus`、`BonusScheduleTests.testMonthEndDueDateStillFallsInTheBonusMonth`、`BonusScheduleTests.testTinyPrincipalWithLargeInterest`、`BonusScheduleTests.testInvariantsHoldAcrossPeriodsMonthSetsAndAmounts`、`BonusScheduleTests.testSplitMatchesMakeForEvenCycles`、`BonusScheduleTests.testSplitInvariantsForEveryUnevenSmallInput` | テストなし | なし | #6、PR #15 |
| [分割払いと同じ記帳と集計](../../openspec/specs/bonus-payments/spec.md#requirement-分割払いと同じ記帳と集計) | `FinanceUseCases.swift`（`registerInstallment` の `.installmentPurchase` の記帳、`recordPayment`）、`PersonalKakeibo/Domain/FinanceRules.swift`（`effectiveMonth`） | `BonusRulesTests.testBonusMonthPaymentsCarryTheirPlannedInterestIntoTheMonthlyCost`、`BonusUseCaseTests.testRegistrationBuildsTheBonusScheduleAndBooksOnlyTheLiability`、`BonusUseCaseTests.testPayingEveryPaymentIncludingBonusMonthsEndsThePlan` | テストなし | なし | #6、PR #15 |
| [ボーナス払いの表示](../../openspec/specs/bonus-payments/spec.md#requirement-ボーナス払いの表示) | `InstallmentViews.swift`（`InstallmentDetailView` の「ボーナス月」「ボーナス加算額」の行、`label(_:)` の「ボーナス月・」、`isBonusPayment`、`bonusMonthsText`）、`PersonalKakeibo/Domain/InstallmentPlan.swift`（`installmentStatus(for:)`） | テストなし（残額の計算は分割払いと共通で `InstallmentUseCaseTests` が検証） | テストなし | なし | #6、PR #15 |
| [取消と一括の繰上返済](../../openspec/specs/bonus-payments/spec.md#requirement-取消と一括の繰上返済) | `FinanceUseCases.swift`（`cancelInstallment`、`prepayInstallment`） | `BonusUseCaseTests.testCancelAfterABonusMonthKeepsRecordedPayments`、`BonusUseCaseTests.testPrepaymentOfABonusPlan`、`BonusUseCaseTests.testPrepaymentWithAFeeBooksOnlyTheFeeAsAnExpense` | テストなし | なし | #6、PR #15 |
| [残りの条件の変更は対象外](../../openspec/specs/bonus-payments/spec.md#requirement-残りの条件の変更は対象外) | `FinanceUseCases.swift`（`changeInstallmentTerms` の拒否、`saveContract` のプラン項目の保護）、`InstallmentViews.swift`（`InstallmentDetailView`: 「ボーナス払いの残りの条件は変更できません。取り消して、登録し直してください。」） | `BonusUseCaseTests.testChangingTermsOfABonusPlanIsRejectedWithoutChanges`、`BonusUseCaseTests.testBonusFieldsCannotBeEditedThroughTheGenericContractEditor` | テストなし | なし | #6、PR #15 |
| [既存の分割払いとの関係](../../openspec/specs/bonus-payments/spec.md#requirement-既存の分割払いとの関係) | `FinanceUseCases.swift`（`registerInstallment` は新しい契約だけを追加）、`FinanceRules.swift`（`generatePayments` はプランの予定を作り直さない） | `BonusUseCaseTests.testExistingInstallmentIsUntouchedByRegisteringABonusPlan`、`BonusRulesTests.testBonusPaymentsAreNeverRegenerated`、`BonusBackupTests.testStoredPlainPlanIsReadUnchangedByTheBonusAwareApp` | テストなし | なし | #6、PR #15 |
| [保存形式の移行と互換性](../../openspec/specs/bonus-payments/spec.md#requirement-保存形式の移行と互換性) | `PersonalKakeibo/Infrastructure/BackupFormat.swift`（`BackupFile.schemaVersion = 6`、`decode` の `schemaVersion < 6` かつ `usesBonusPlans` で `StoreError.invalidData`）、`FinanceRules.swift`（`validateInstallmentPlans`） | `BonusBackupTests.testBonusPlanRoundTripsThroughV6`、`BonusBackupTests.testV5BackupWithAPlainPlanStillLoadsButCannotCarryBonusPlans`、`BonusBackupTests.testInconsistentBonusFieldsAreRejected`、`BonusRulesTests.testBonusFieldsRoundTripThroughJSON`、`BonusRulesTests.testPlanWithoutBonusDecodesUnchangedAndIsNotABonusPlan`、`BonusUseCaseTests.testBonusPlanSurvivesBackupAfterActivity` | テストなし | なし | #6、PR #15 |

## fresh-start

原本: [`openspec/specs/fresh-start/spec.md`](../../openspec/specs/fresh-start/spec.md)。由来はすべて fresh-start-menu-and-product-readiness（Issue なし、`v0.1.0`）。

| 要件 | 実装 | 単体テスト | UI テスト | 実機確認 | 由来 |
|---|---|---|---|---|---|
| [空の家計簿向け初回入口](../../openspec/specs/fresh-start/spec.md#requirement-空の家計簿向け初回入口) | `KakeiboViewModel.swift`（`shouldShowWelcome`: カテゴリを判定に含めない）、`PersonalKakeibo/Infrastructure/DevicePreferences.swift`（`hasCompletedWelcome`、`completeWelcome`）、`ContentView.swift`（`FreshStartView`） | `FreshStartTests.testWelcomeAppearsOnlyForEmptyUserDataAndCanBeDismissedPermanently`、`FreshStartTests.testWelcomeDoesNotInterruptEachKindOfExistingData` | `FreshStartNavigationUITests.testWelcomeActionsAndManagementNavigation`（「新しい家計簿を始める」）、`PersistentLaunchUITests.testSavedContractAndAssetSurviveRestart`（再起動後に案内が出ない。CI 外） | [初回入口と管理](../device-validation.md#初回入口と管理) 1、7 | Issue なし |
| [最初の操作の選択](../../openspec/specs/fresh-start/spec.md#requirement-最初の操作の選択) | `ContentView.swift`（`FreshStartView` の「収支を記録する」「サブスクリプションを追加」「分割払いを登録」「所有物を追加」「後で始める」、`ContentView.body` のクロージャ） | `FreshStartTests.testWelcomeAppearsOnlyForEmptyUserDataAndCanBeDismissedPermanently` | `FreshStartNavigationUITests.testWelcomeActionsAndManagementNavigation`、`RegistrationEntryUITests.testWelcomeInstallmentOpensTheEditorAndDoesNotSwitchTabs`、`SubscriptionServiceSelectionUITests.testAWelcomeCatalogVisibilityAndCancelledCreation` | [初回入口と管理](../device-validation.md#初回入口と管理) 2、3 | Issue なし |
| [作成失敗時の保護](../../openspec/specs/fresh-start/spec.md#requirement-作成失敗時の保護) | `FinanceUseCases.swift`（`apply`: 一つの保存）、`PersonalKakeibo/Infrastructure/Store.swift`（`commit`、`apply(_:expecting:)`）、`PersonalKakeibo/Presentation/SubscriptionQuickView.swift`（`save` の `error`）、`PersonalKakeibo/Presentation/FinanceAssetsView.swift`（`AssetEditorView`） | `FreshStartTests.testNewContractAndAssetDoNotPartiallySaveOnFailure` | `FreshStartNavigationUITests.testSavedEditorsAndHome`（「保存できませんでした」の後も入力が残る。管理からの入力で確認し、初回入口からではない） | [初回入口と管理](../device-validation.md#初回入口と管理) 3 | Issue なし |

## history-contract-payments

原本: [`openspec/specs/history-contract-payments/spec.md`](../../openspec/specs/history-contract-payments/spec.md)。由来はすべて show-contract-payments-in-history（Issue #41、PR #47）。

| 要件 | 実装 | 単体テスト | UI テスト | 実機確認 | 由来 |
|---|---|---|---|---|---|
| [履歴の支払予定](../../openspec/specs/history-contract-payments/spec.md#requirement-履歴の支払予定) | `PersonalKakeibo/Domain/HistoryPayments.swift`（`HistoryPaymentRow`、`FinanceRules.historyPayments`）、`ContentView.swift`（`HistoryView.paymentRows`、`scheduledRow`、節の見出し「支払予定（総支出に含みません）」） | `HistoryPaymentsTests.testPendingPaymentsOfEveryKindAreListedForTheMonthTheyFallDueIn`、`HistoryPaymentsTests.testSkippedAndCancelledPaymentsAndPaymentsWithoutAContractAreLeftOut`、`HistoryPaymentsTests.testAPaymentWithoutAnAccountHasNoAccountName` | `HistoryPaymentsUITests.testScheduledPaymentsOfTheMonthAreListedAndLeaveTheTotalAlone` | [履歴の契約の支払い（#41）](../device-validation.md#履歴の契約の支払い41) 1、4 | #41、PR #47 |
| [履歴の分割払い・ローンの支払い](../../openspec/specs/history-contract-payments/spec.md#requirement-履歴の分割払いローンの支払い) | `HistoryPayments.swift`（`Phase.recorded`）、`ContentView.swift`（`HistoryView.items`、`recordedPaymentRow`: 「分割・返済の支払い」「うち利息は、同じ日の支出に計上済みです。」） | `HistoryPaymentsTests.testARecordedInstallmentPaymentIsListedByItsSettlementDateWithItsSplit`、`HistoryPaymentsTests.testARecordedSubscriptionPaymentIsNotListedBecauseItIsATransaction` | `HistoryPaymentsUITests.testARecordedInstallmentPaymentShowsTheWholePaymentAndItsSplit` | [履歴の契約の支払い（#41）](../device-validation.md#履歴の契約の支払い41) 3 | #41、PR #47 |
| [絞り込み中の支払い行](../../openspec/specs/history-contract-payments/spec.md#requirement-絞り込み中の支払い行) | `ContentView.swift`（`HistoryView.paymentRows` の `guard filter == nil, !savingsOnly`） | テストなし | `HistoryPaymentsUITests.testTheSavingsFilterHidesThePaymentRows`（節約可能のみ。ジャンルの絞り込みはテストなし） | [履歴の契約の支払い（#41）](../device-validation.md#履歴の契約の支払い41) 4 | #41、PR #47 |
| [履歴の支払い行の操作](../../openspec/specs/history-contract-payments/spec.md#requirement-履歴の支払い行の操作) | `ContentView.swift`（`scheduledRow` → `openPaymentsInManagement`、`recordedPaymentRow` の `accessibilityHint("表示専用です")`）、`PersonalKakeibo/Presentation/FinanceViewModel.swift`（`openPaymentsInManagement`） | テストなし | `HistoryPaymentsUITests.testAScheduledPaymentOpensTheScheduledPaymentsInManagement`（VoiceOver のヒントはテストなし） | [履歴の契約の支払い（#41）](../device-validation.md#履歴の契約の支払い41) 2、3、6 | #41、PR #47 |
| [支払予定の処理済みの額と日付](../../openspec/specs/history-contract-payments/spec.md#requirement-支払予定の処理済みの額と日付) | `PersonalKakeibo/Presentation/FinanceHubView.swift`（`ScheduledPaymentsView.processedDetail`、`paidDate`） | テストなし | `HistoryPaymentsUITests.testTheProcessedListShowsTheAmountAndThePaidDate` | [履歴の契約の支払い（#41）](../device-validation.md#履歴の契約の支払い41) 5 | #41、PR #47 |

## installment-payments

原本: [`openspec/specs/installment-payments/spec.md`](../../openspec/specs/installment-payments/spec.md)。最初の 9 件は add-installment-payments（#5、PR #14、`v0.2.0`）、次の 4 件は simplify-installment-registration（#21、PR #29）、最後の 3 件と「詳細項目の開示」の変更は elevate-installment-category-and-asset（#43、PR #45）。

| 要件 | 実装 | 単体テスト | UI テスト | 実機確認 | 由来 |
|---|---|---|---|---|---|
| [分割払いの登録](../../openspec/specs/installment-payments/spec.md#requirement-分割払いの登録) | `FinanceUseCases.swift`（`InstallmentInput`、`registerInstallment`）、`InstallmentSchedule.swift`（`cycleRange`）、`InstallmentViews.swift`（`InstallmentRegisterView.problem`、`save`）、`FinanceRules.swift`（`validateInstallmentPlans`） | `InstallmentRulesTests.testRegisteredPlanIsValid`、`InstallmentRulesTests.testRejectsInvalidPlanContracts`、`InstallmentUseCaseTests.testRegistrationCreatesEveryPaymentAndBooksOnlyTheLiability`、`InstallmentUseCaseTests.testRegistrationCanCreateALinkedAssetAndRejectsInvalidInputAtomically` | `InstallmentRegistrationUITests.testFeeFreeEstimateAndAccountsCreatedInlineLeadToARegisteredPlan`、`InstallmentRegistrationUITests.testRegistrationIsBlockedUntilAccountsExist` | [分割払いの簡易登録（#21）](../device-validation.md#分割払いの簡易登録21) 2、3 | #5、PR #14 |
| [支払予定の金額と端数](../../openspec/specs/installment-payments/spec.md#requirement-支払予定の金額と端数) | `InstallmentSchedule.swift`（`InstallmentSchedule.make`、`split`、`proportionalShare`、`InstallmentPayment`） | `InstallmentScheduleTests.testRemainderGoesToTheLastCycle`、`InstallmentScheduleTests.testEvenSplitWithInterest`、`InstallmentScheduleTests.testNoInterestWhenTotalEqualsPrincipal`、`InstallmentScheduleTests.testTinyPrincipalWithLargeInterest`、`InstallmentScheduleTests.testInvariantsHoldForEverySmallInput`、`InstallmentScheduleTests.testBoundaryInputs`、`InstallmentScheduleTests.testRejectsOutOfRangeInput` | テストなし | なし | #5、PR #14 |
| [登録時の記帳と集計への反映](../../openspec/specs/installment-payments/spec.md#requirement-登録時の記帳と集計への反映) | `FinanceUseCases.swift`（`registerInstallment` の `PostingKind.installmentPurchase`、`recordPayment`）、`FinanceRules.swift`（`effectiveMonth`、`accountBalance`） | `InstallmentRulesTests.testEffectiveCostUsesPlannedThenActualInterestAndSkipsCancelled`、`InstallmentRulesTests.testRejectsMissingOrWrongPurchasePosting`、`InstallmentUseCaseTests.testRegistrationCreatesEveryPaymentAndBooksOnlyTheLiability`、`InstallmentUseCaseTests.testPayingEveryCycleEndsThePlanWithOnlyInterestAsExpense` | テストなし | なし | #5、PR #14 |
| [支払確認での内訳](../../openspec/specs/installment-payments/spec.md#requirement-支払確認での内訳) | `FinanceHubView.swift`（`PaymentActionView` の初期値 `suggestedSplit`）、`InstallmentPlan.swift`（`FinanceState.suggestedSplit`）、`FinanceUseCases.swift`（`recordPayment`） | `InstallmentUseCaseTests.testConfirmingPaymentsUsesPlannedSplitAndAllowsActualAmounts`、`InstallmentUseCaseTests.testPrincipalAbovePurchaseAmountAndMismatchedLastPaymentAreRejected`、`InstallmentRulesTests.testRejectsRecordedPrincipalAbovePurchaseAmount`、`InstallmentUseCaseTests.testSkippingAPlanPaymentIsRejected` | テストなし | なし | #5、PR #14 |
| [残り回数と残額の表示](../../openspec/specs/installment-payments/spec.md#requirement-残り回数と残額の表示) | `InstallmentPlan.swift`（`InstallmentStatus`、`installmentStatus(for:)`）、`InstallmentViews.swift`（`InstallmentDetailView`） | `InstallmentUseCaseTests.testCancelAfterSomePaymentsKeepsRecordedOnes`、`InstallmentUseCaseTests.testPayingEveryCycleEndsThePlanWithOnlyInterestAsExpense`、`InstallmentRulesTests.testPlanStateReportsItUsesInstallmentPlans` | テストなし（一覧の「残り○回」は `RegistrationEntryUITests.testFilterNarrowsTheListButNotTheTotalAndInstallmentRowShowsWhatIsLeft`） | なし | #5、PR #14 |
| [分割払いの取消](../../openspec/specs/installment-payments/spec.md#requirement-分割払いの取消) | `FinanceUseCases.swift`（`cancelInstallment`、`openPlan`、`cancelPending`、`endContract`）、`InstallmentViews.swift`（`InstallmentDetailView` の「分割払いを取り消しますか？」） | `InstallmentUseCaseTests.testCancelBeforeAnyPaymentRestoresTheLiability`、`InstallmentUseCaseTests.testCancelAfterSomePaymentsKeepsRecordedOnes` | テストなし | なし | #5、PR #14 |
| [一括の繰上返済](../../openspec/specs/installment-payments/spec.md#requirement-一括の繰上返済) | `FinanceUseCases.swift`（`prepayInstallment`）、`InstallmentViews.swift`（`InstallmentAction`、`InstallmentActionView` の「一括で繰上返済」） | `InstallmentUseCaseTests.testPrepaymentPaysRemainingPrincipalAndFeeOnly`、`InstallmentUseCaseTests.testPrepaymentWithoutFeeAddsNoExpense` | テストなし | なし | #5、PR #14 |
| [残りの条件の変更](../../openspec/specs/installment-payments/spec.md#requirement-残りの条件の変更) | `FinanceUseCases.swift`（`changeInstallmentTerms`）、`InstallmentViews.swift`（`InstallmentActionView` の「残りの条件を変更」） | `InstallmentUseCaseTests.testChangingTermsRebuildsOnlyPendingPayments` | テストなし | なし | #5、PR #14 |
| [保存形式の移行と互換性](../../openspec/specs/installment-payments/spec.md#requirement-保存形式の移行と互換性) | `BackupFormat.swift`（`decode` の `schemaVersion < 5` かつ `usesInstallmentPlans` で `StoreError.invalidData`、`validate`）、`FinanceRules.swift`（`validateInstallmentPlans`） | `InstallmentBackupTests.testBackupIsCurrentVersionAndInstallmentPlanRoundTrips`、`InstallmentBackupTests.testOlderBackupVersionsStillLoadAndCannotCarryPlans`、`InstallmentBackupTests.testInconsistentPlanIsRejectedOnEncodeAndDecode`、`InstallmentBackupTests.testV4StoreWithLegacyInstallmentOpensUnchanged`、`InstallmentRulesTests.testLegacyDataWithoutPlanFieldsDecodesUnchanged`、`InstallmentUseCaseTests.testPlanSurvivesBackupRoundTripAfterActivity` | テストなし | なし | #5、PR #14 |
| [手数料なしの簡易入力](../../openspec/specs/installment-payments/spec.md#requirement-手数料なしの簡易入力) | `InstallmentViews.swift`（`hasFee`、「手数料・利息あり」、`parsed`） | `InstallmentScheduleTests.testFeeFreeEvenSplit`、`InstallmentScheduleTests.testFeeFreeRemainderGoesToTheLastCycle` | `InstallmentRegistrationUITests.testFeeToggleIsOffByDefaultAndShowsTheTotalWhenOn`、`InstallmentRegistrationUITests.testFeeFreeEstimateAndAccountsCreatedInlineLeadToARegisteredPlan` | [分割払いの簡易登録（#21）](../device-validation.md#分割払いの簡易登録21) 2、3 | #21、PR #29 |
| [月々の支払額の目安の即時表示](../../openspec/specs/installment-payments/spec.md#requirement-月々の支払額の目安の即時表示) | `InstallmentViews.swift`（`schedule`、`estimate`、`problem`）、`BonusSchedule.swift`（`bonusFlags`） | テストなし（計算は `InstallmentScheduleTests`・`BonusScheduleTests` と共通） | `InstallmentRegistrationUITests.testFeeFreeEstimateAndAccountsCreatedInlineLeadToARegisteredPlan`（「33,333円」「最終回 33,334円」）、`InstallmentRegistrationUITests.testFeeToggleIsOffByDefaultAndShowsTheTotalWhenOn`（「11,000円」）。ボーナス指定時の表示はテストなし | [分割払いの簡易登録（#21）](../device-validation.md#分割払いの簡易登録21) 2、5 | #21、PR #29 |
| [詳細項目の開示](../../openspec/specs/installment-payments/spec.md#requirement-詳細項目の開示) | `InstallmentViews.swift`（`showDetails`、`installment.detailsToggle`、`problemInDetails` と `onChange` による自動展開、`categoryId` の初期値） | テストなし | `InstallmentRegistrationUITests.testDetailsAreFoldedByDefaultAndOpenWithTheButton`、`InstallmentRegistrationUITests.testExpenseCategoryIsOnTheFirstScreenAndSelectable`（エラー時の自動展開はテストなし） | [分割払いの簡易登録（#21）](../device-validation.md#分割払いの簡易登録21) 4、[分割払いの支出カテゴリと所有物の登録（#43）](../device-validation.md#分割払いの支出カテゴリと所有物の登録43) 1 | #21、PR #29。#43、PR #45 で MODIFIED |
| [登録画面内での口座の作成](../../openspec/specs/installment-payments/spec.md#requirement-登録画面内での口座の作成) | `PersonalKakeibo/Presentation/QuickAccountView.swift`（`QuickAccountRole`、`QuickAccountView.create`）、`InstallmentViews.swift`（`creatingAccount`、「支払元（現金・銀行口座）を追加」「未払口座（カード・借入金）を追加」） | テストなし | `InstallmentRegistrationUITests.testFeeFreeEstimateAndAccountsCreatedInlineLeadToARegisteredPlan`、`InstallmentRegistrationUITests.testCancellingAccountCreationCreatesNothing`、`InstallmentRegistrationUITests.testRegistrationIsBlockedUntilAccountsExist` | [分割払いの簡易登録（#21）](../device-validation.md#分割払いの簡易登録21) 1 | #21、PR #29 |
| [所有物としての登録の入力項目](../../openspec/specs/installment-payments/spec.md#requirement-所有物としての登録の入力項目) | `InstallmentViews.swift`（`registerAsset`、`usefulYears`・`usefulMonths`・`residual`・`assetKind`、`usefulTotalMonths`、`assetProblem`、`assetKindBinding`）、`FinanceUseCases.swift`（`InstallmentInput.AssetInput`、`registerInstallment` の `OwnedAsset`） | `InstallmentUseCaseTests.testAssetKindAndResidualAreSavedAndFeedTheEffectiveMonth`、`InstallmentUseCaseTests.testRegistrationCanCreateALinkedAssetAndRejectsInvalidInputAtomically` | `InstallmentRegistrationUITests.testAssetFieldsShowTheEstimateAndRejectAnOutOfRangeLife` | [分割払いの支出カテゴリと所有物の登録（#43）](../device-validation.md#分割払いの支出カテゴリと所有物の登録43) 3、4、5 | #43、PR #45 |
| [実質コストの目安の表示](../../openspec/specs/installment-payments/spec.md#requirement-実質コストの目安の表示) | `PersonalKakeibo/Domain/AssetCostEstimate.swift`（`AssetCostEstimate`、`FinanceRules.assetCostEstimate`）、`InstallmentViews.swift`（`assetEstimate`、`installment.assetEstimate`、`installment.assetHint`） | `AssetCostEstimateTests.testEvenSplitOverThreeYears`、`AssetCostEstimateTests.testResidualValueIsLeftOutOfTheSpread`、`AssetCostEstimateTests.testFirstAndLastMonthFollowTheExactShares`、`AssetCostEstimateTests.testResidualEqualToThePriceCostsNothing`、`AssetCostEstimateTests.testOneMonthTakesTheWholeCost`、`AssetCostEstimateTests.testValuesAnAssetCannotHaveGiveNoEstimate` | `InstallmentRegistrationUITests.testAssetFieldsShowTheEstimateAndRejectAnOutOfRangeLife`、`InstallmentRegistrationUITests.testExpenseCategoryIsOnTheFirstScreenAndSelectable`（注記） | [分割払いの支出カテゴリと所有物の登録（#43）](../device-validation.md#分割払いの支出カテゴリと所有物の登録43) 2、4 | #43、PR #45 |
| [実質家計簿への反映](../../openspec/specs/installment-payments/spec.md#requirement-実質家計簿への反映) | `FinanceRules.swift`（`effectiveMonth`、`assetAllocated`、`allocatedYen`） | `InstallmentUseCaseTests.testAssetKindAndResidualAreSavedAndFeedTheEffectiveMonth`、`FinanceRulesTests.testAssetAllocationSumsExactlyAndAnnualExample` | テストなし | [分割払いの支出カテゴリと所有物の登録（#43）](../device-validation.md#分割払いの支出カテゴリと所有物の登録43) 5 | #43、PR #45 |

## legacy-import-retirement

原本: [`openspec/specs/legacy-import-retirement/spec.md`](../../openspec/specs/legacy-import-retirement/spec.md)。由来はすべて fresh-start-menu-and-product-readiness（Issue なし、`v0.1.0`）。

| 要件 | 実装 | 単体テスト | UI テスト | 実機確認 | 由来 |
|---|---|---|---|---|---|
| [旧 LifeCost 読込の停止](../../openspec/specs/legacy-import-retirement/spec.md#requirement-旧-lifecost-読込の停止) | 機能の不在で満たす。`PersonalKakeibo/` に旧 LifeCost の取込の画面・Use Case・起動時の共有ファイルの読込がない（[検証記録](../validation.md#fresh-start-menu-and-product-readiness2026-10-26) の参照検索）。`LocalPackages/LifeCostIntegration` は、保存済みデータの型として残る（`PaymentRecord` を `ImportedPayment.source`・`ScheduledPayment.legacySource` が使う） | テストなし | `FreshStartNavigationUITests.testWelcomeActionsAndManagementNavigation`（「旧アプリを読み込む」がない） | [初回入口と管理](../device-validation.md#初回入口と管理) 1、6 | Issue なし |
| [保存済みデータの保持](../../openspec/specs/legacy-import-retirement/spec.md#requirement-保存済みデータの保持) | `PersonalKakeibo/Domain/LifeCostPayments.swift`（`ImportedPayment`、`LifeCostSetting`、`LifeCostValidation.validate`）、`PersonalKakeibo/Infrastructure/StoredModels.swift`（取込履歴の保存モデル）、`Store.swift`（`snapshot`、`displaySnapshot`）、`KakeiboViewModel.swift`（`importedPayments`、`lifeCostSettings`） | `LegacyRetentionTests.testExistingLegacyValuesSurviveReopenAndKakeiboBackup` | テストなし | [初回入口と管理](../device-validation.md#初回入口と管理) 7 | Issue なし |
| [家計簿バックアップの維持](../../openspec/specs/legacy-import-retirement/spec.md#requirement-家計簿バックアップの維持) | `BackupFormat.swift`（`encode`、`decode`、`preview`、`csv`）、`LifeCostPayments.swift`（`LifeCostValidation.protectRestore`）、`KakeiboViewModel.swift`（`exportData`、`previewImport`、`restore`）、`PersonalKakeibo/Presentation/SettingsView.swift`（`SettingsView` の「ファイル」） | `LegacyRetentionTests.testExistingLegacyValuesSurviveReopenAndKakeiboBackup`、`PersistenceTests.testBackupRoundTripAndRepeatedImport`、`PersistenceTests.testInvalidImportAndStalePreviewDoNotWrite`、`SavingsTests.testFlagEditingBackupRestoreLegacyAndCSV` | テストなし | [初回入口と管理](../device-validation.md#初回入口と管理) の後半の一覧 8、9（CloudKit 構成の確認、未実施） | Issue なし |

## monthly-commitment-overview

原本: [`openspec/specs/monthly-commitment-overview/spec.md`](../../openspec/specs/monthly-commitment-overview/spec.md)。由来はすべて home-commitment-overview（Issue #23、PR #34）。

| 要件 | 実装 | 単体テスト | UI テスト | 実機確認 | 由来 |
|---|---|---|---|---|---|
| [ホーム先頭の予算と固定的な支払いのカード](../../openspec/specs/monthly-commitment-overview/spec.md#requirement-ホーム先頭の予算と固定的な支払いのカード) | `PersonalKakeibo/Presentation/CommitmentCard.swift`（`CommitmentCard`）、`ContentView.swift`（`AnalyticsView.body` で `MonthControl` の直後、`modePicker` の前に置く） | `CommitmentOverviewTests.testNothingRegisteredGivesZeros` | `HomeCommitmentUITests.testCardShowsBudgetEstimateInstallmentsAndShare`、`HomeCommitmentUITests.testCardStaysOnTopInTheEffectiveView` | [ホームの予算と固定的な支払いのカード（#23）](../device-validation.md#ホームの予算と固定的な支払いのカード23) 1 | #23、PR #34 |
| [月額換算の目安の範囲と表記](../../openspec/specs/monthly-commitment-overview/spec.md#requirement-月額換算の目安の範囲と表記) | `PersonalKakeibo/Domain/CommitmentOverview.swift`（`CommitmentOverview`、`FinanceRules.commitmentOverview`）、`IntegratedFinance.swift`（`BillingInterval.monthlyEquivalent`）、`CommitmentCard.swift`（`commitmentRows` の「約」と注記） | `CommitmentOverviewTests.testAYearlySubscriptionIsAThousandAMonth`、`CommitmentOverviewTests.testEndedContractsInstallmentsAndLoansAreNotInTheEstimate`、`CommitmentOverviewTests.testThisMonthsInstallmentAndLoanPaymentsAreCountedSeparately`、`CommitmentOverviewTests.testUnconfirmedSubscriptionsOfTheMonthAreCountedAndEndedOnesAreNot` | `HomeCommitmentUITests.testCardShowsBudgetEstimateInstallmentsAndShare` | [ホームの予算と固定的な支払いのカード（#23）](../device-validation.md#ホームの予算と固定的な支払いのカード23) 2 | #23、PR #34 |
| [予算に対する固定的な支払いの割合](../../openspec/specs/monthly-commitment-overview/spec.md#requirement-予算に対する固定的な支払いの割合) | `CommitmentOverview.swift`（`budgetPercent`、`exceedsBudget`）、`CommitmentCard.swift`（「予算の\(percent)%」「予算を超えています（予算の\(percent)%）」、`budgetRows` の「予算を設定」） | `CommitmentOverviewTests.testTheShareOfTheBudgetIsAWholePercent`、`CommitmentOverviewTests.testExceedingTheBudgetIsReported`、`CommitmentOverviewTests.testWithoutABudgetThereIsNoShare` | `HomeCommitmentUITests.testCardShowsBudgetEstimateInstallmentsAndShare`、`HomeCommitmentUITests.testWithoutABudgetThereIsNoShareAndTheBudgetCanBeSetFromHome`（超過の文言はテストなし） | [ホームの予算と固定的な支払いのカード（#23）](../device-validation.md#ホームの予算と固定的な支払いのカード23) 2、3 | #23、PR #34 |
| [ホームからの月間予算の設定](../../openspec/specs/monthly-commitment-overview/spec.md#requirement-ホームからの月間予算の設定) | `CommitmentCard.swift`（`MonthlyBudgetSheet`）、`PersonalKakeibo/Presentation/MonthlyBudgetEditor.swift`（`MonthlyBudgetEditor`、設定タブと共用）、`PersonalKakeibo/Application/SettingsUseCases.swift`（`setBudget`） | `PersistenceTests.testBudgetAndCategoryRules` | `HomeCommitmentUITests.testWithoutABudgetThereIsNoShareAndTheBudgetCanBeSetFromHome`（設定タブにも同じ値）、`HomeCommitmentUITests.testAnEmptyBudgetIsRejectedAndTheSheetStaysOpen` | [ホームの予算と固定的な支払いのカード（#23）](../device-validation.md#ホームの予算と固定的な支払いのカード23) 4 | #23、PR #34 |
| [カードからの遷移](../../openspec/specs/monthly-commitment-overview/spec.md#requirement-カードからの遷移) | `CommitmentCard.swift`（`row(_:_:filter:)`: `contractFilter`、`managementPath = [.contracts]`、`selectedTab = 3`）、`PersonalKakeibo/Domain/ContractFilter.swift`（`ContractFilter`） | テストなし | `HomeCommitmentUITests.testRowsOpenTheContractListFilteredToTheirKind` | [ホームの予算と固定的な支払いのカード（#23）](../device-validation.md#ホームの予算と固定的な支払いのカード23) 5 | #23、PR #34 |

## number-field-units

原本: [`openspec/specs/number-field-units/spec.md`](../../openspec/specs/number-field-units/spec.md)。由来はすべて show-number-field-units（Issue #32、PR #33）。

| 要件 | 実装 | 単体テスト | UI テスト | 実機確認 | 由来 |
|---|---|---|---|---|---|
| [数値の入力欄の項目名と単位](../../openspec/specs/number-field-units/spec.md#requirement-数値の入力欄の項目名と単位) | `PersonalKakeibo/Presentation/UnitField.swift`（`UnitField`）。利用: `InstallmentViews.swift`（購入額・支払総額・支払回数・加算額・使用予定・予想残存価値）、`SubscriptionQuickView.swift`（予定支払額）、`PersonalKakeibo/Presentation/RecordCorrectionView.swift`（金額） | テストなし | `InstallmentRegistrationUITests.testNumberFieldsShowTheirNameAndUnitEvenWhenFilled`、`SubscriptionQuickUITests.testFourFieldsAreEnoughToSave`（`予定支払額（円）`） | [数値の入力欄の項目名と単位（#32）](../device-validation.md#数値の入力欄の項目名と単位32) 1、2 | #32、PR #33 |
| [項目名と単位の読み上げ](../../openspec/specs/number-field-units/spec.md#requirement-項目名と単位の読み上げ) | `UnitField.swift`（`accessibilityLabel("\(title)（\(unit)）")`、単位の `Text` は `accessibilityHidden`、`LabeledContent`） | テストなし | `InstallmentRegistrationUITests.testNumberFieldsShowTheirNameAndUnitEvenWhenFilled`（ラベル `支払回数（回）`）。最大の文字サイズはテストなし | [数値の入力欄の項目名と単位（#32）](../device-validation.md#数値の入力欄の項目名と単位32) 3 | #32、PR #33 |
| [入力の挙動の維持](../../openspec/specs/number-field-units/spec.md#requirement-入力の挙動の維持) | `UnitField.swift`（`keyboardType(.numberPad)`、`text` は単位を含まない）、`PersonalKakeibo/Domain/Calculations.swift`（`AmountValidator.parse`） | テストなし | `SubscriptionQuickUITests.testFourFieldsAreEnoughToSave`（一覧に「予定 1,490円／1か月」）。分割払いの保存値の確認は要確認 | [数値の入力欄の項目名と単位（#32）](../device-validation.md#数値の入力欄の項目名と単位32) 4 | #32、PR #33 |

## recorded-payment-corrections

原本: [`openspec/specs/recorded-payment-corrections/spec.md`](../../openspec/specs/recorded-payment-corrections/spec.md)。由来はすべて correct-recorded-subscription-payments（PR #46）。

| 要件 | 実装 | 単体テスト | UI テスト | 実機確認 | 由来 |
|---|---|---|---|---|---|
| [履歴での特別な記録の変更不可](../../openspec/specs/recorded-payment-corrections/spec.md#requirement-履歴での特別な記録の変更不可) | `PersonalKakeibo/Domain/RecordLink.swift`（`RecordLink`、`isLocked`、`FinanceRules.recordLink`、`isSettlementContract`）、`ContentView.swift`（`EditTransactionView.lockedReason`・`disabled(locked)`・「管理の「支払予定」を開く」、`HistoryView.transactionRow` の `swipeActions`） | `RecordLinkTests.testInstallmentAndLoanInterestAreLocked`、`RecordLinkTests.testARefundLocksWhateverTheTransactionIsTiedTo`、`RecordLinkTests.testAPaymentWhoseContractIsGoneIsNotChanged`、`RecordedPaymentTests.testTheInterestOfAnInstallmentPaymentAndARefundedTransactionAreLocked` | `RecordedPaymentUITests.testTheInterestOfAnInstallmentPaymentIsGreyedOutAndPointsToManagement`、`RecordedPaymentUITests.testARefundedExpenseIsGreyedOutButAnOrdinaryOneIsEditable`、`RecordedPaymentUITests.testSwipingTheInterestOfAnInstallmentOffersManagementInsteadOfDelete` | [確定した契約の支払いの記録の訂正（#40）](../device-validation.md#確定した契約の支払いの記録の訂正40) 2、6 | #40、PR #46 |
| [特別な記録以外の履歴の編集](../../openspec/specs/recorded-payment-corrections/spec.md#requirement-特別な記録以外の履歴の編集) | `FinanceUseCases.swift`（`updateManual`）、`KakeiboViewModel.swift`（`update`）、`RecordLink.swift`（`.simplePayment`、`.none`） | `RecordLinkTests.testAnOrdinaryTransactionIsNotTied`、`RecordLinkTests.testASubscriptionPaymentIsTiedButNotLocked`、`RecordLinkTests.testOnlyTheTransactionOfThePaymentIsTied`、`RecordedPaymentTests.testEditingASubscriptionRecordKeepsItsPaymentAndPostingInStep` | `RecordedPaymentUITests.testASubscriptionRecordCanBeAdjustedFromTheHistory`、`RecordedPaymentUITests.testARefundedExpenseIsGreyedOutButAnOrdinaryOneIsEditable` | [確定した契約の支払いの記録の訂正（#40）](../device-validation.md#確定した契約の支払いの記録の訂正40) 1、2 | #40、PR #46 |
| [管理での記録済みの支払いの書き換え](../../openspec/specs/recorded-payment-corrections/spec.md#requirement-管理での記録済みの支払いの書き換え) | `PersonalKakeibo/Application/RecordedPaymentUseCases.swift`（`correctRecordedPayment`、`correctSimple`、`billingDayChange`、`reanchored`、`nextMonthStart`）、`RecordCorrectionView.swift`（`RecordCorrectionView.save`）、`FinanceHubView.swift`（`ScheduledPaymentsView` の「処理済み」の行 → `correcting`） | `RecordedPaymentTests.testRewritingASubscriptionPaymentReflectsTheAmountAndTheDayInTheFollowingPayments`、`RecordedPaymentTests.testTheBillingDayIsClampedToTheShortMonthsThatFollow`、`RecordedPaymentTests.testADayThatTheFirstMonthIsTooShortForMovesTheAnchorForwardByWholeCycles`、`RecordedPaymentTests.testAHandEditedFollowingPaymentIsKeptForAnAmountChangeAndRebuiltForADayChange`、`RecordedPaymentTests.testRewritingARecordTouchesNothingWhenItIsRefused` | `RecordedPaymentUITests.testASubscriptionPaymentIsRewrittenFromManagementAndTheHistoryFollows` | [確定した契約の支払いの記録の訂正（#40）](../device-validation.md#確定した契約の支払いの記録の訂正40) 3 | #40、PR #46 |
| [分割払い・ローンの記録の書き換え](../../openspec/specs/recorded-payment-corrections/spec.md#requirement-分割払いローンの記録の書き換え) | `RecordedPaymentUseCases.swift`（`correctSettlement`）、`RecordCorrectionView.swift`（`settlement`、`correction.amountFixed` と案内文） | `RecordedPaymentTests.testRewritingAnInstallmentPaymentMovesItsRecordsTogetherAndKeepsTheAmounts`、`RecordedPaymentTests.testAnInstallmentPaymentsAmountCannotBeRewritten` | `RecordedPaymentUITests.testAnInstallmentPaymentKeepsItsAmountButCanBeTakenBackToPending` | [確定した契約の支払いの記録の訂正（#40）](../device-validation.md#確定した契約の支払いの記録の訂正40) 4 | #40、PR #46 |
| [記録済みの支払いの取り消し](../../openspec/specs/recorded-payment-corrections/spec.md#requirement-記録済みの支払いの取り消し) | `RecordedPaymentUseCases.swift`（`revertRecordedPayment`）、`Store.swift`（`revertRecordedPayment(id:to:)`）、`ContentView.swift`（`HistoryView` の「支払いの記録を取り消しますか？」、`revert(to:)`）、`RecordCorrectionView.swift`（`revert(to:)`、`canSkip`） | `RecordedPaymentTests.testTakingARecordBackToPendingRemovesItsRecordsAndLetsItBeRecordedAgain`、`RecordedPaymentTests.testTakingARecordBackAsSkippedKeepsItOutOfThePendingPayments`、`RecordedPaymentTests.testTakingARecordBackIsRefusedForRefundsStatusesItCannotHaveAndOtherStates`、`RecordedPaymentTests.testAFailedSaveLeavesTheRecordAsItWas`、`PaymentRevertTests.testOtherContractsGoBackToPendingOrSkippedUnlessRefunded` | `RecordedPaymentUITests.testDeletingASubscriptionRecordAsksWhatThePaymentBecomes`、`RecordedPaymentUITests.testASubscriptionPaymentCanBeTakenBackFromManagement` | [確定した契約の支払いの記録の訂正（#40）](../device-validation.md#確定した契約の支払いの記録の訂正40) 5 | #40、PR #46 |
| [分割払い・ローンの記録の取り消し](../../openspec/specs/recorded-payment-corrections/spec.md#requirement-分割払いローンの記録の取り消し) | `PersonalKakeibo/Domain/PaymentRevert.swift`（`PaymentRevertRefusal`、`FinanceRules.revertStatuses`、`revertRefusal`）、`Store.swift`（`revertRecordedPayment(id:to:)`）、`RecordCorrectionView.swift`（`revertRefusal`） | `PaymentRevertTests.testAPlanGoesBackToPendingOnlyFromItsNewestPayment`、`PaymentRevertTests.testAPlanThatWasRebuiltOrCancelledCannotGoBack`、`RecordedPaymentTests.testTakingTheNewestInstallmentPaymentBackRestoresTheAccountsAndThePlan`、`RecordedPaymentTests.testOnlyTheNewestInstallmentPaymentCanBeTakenBack`、`RecordedPaymentTests.testTakingTheLastPaymentBackOpensTheEndedPlanAgain`、`RecordedPaymentTests.testAPlanWhoseTermsChangedCannotTakeAnEarlierPaymentBack`、`RecordedPaymentTests.testALoanPaymentCanBeTakenBackAsSkipped` | `RecordedPaymentUITests.testAnInstallmentPaymentKeepsItsAmountButCanBeTakenBackToPending` | [確定した契約の支払いの記録の訂正（#40）](../device-validation.md#確定した契約の支払いの記録の訂正40) 7 | #48（変更は #40 の中で実施）、PR #46 |
| [支払日の変更と記録済みの期間](../../openspec/specs/recorded-payment-corrections/spec.md#requirement-支払日の変更と記録済みの期間) | `FinanceUseCases.swift`（`saveContract` の `generationStart`、`periodAfterLastProcessed`） | `RecordedPaymentTests.testMovingTheBillingDayAfterARecordedPaymentDoesNotBillThatMonthAgain` | テストなし | [確定した契約の支払いの記録の訂正（#40）](../device-validation.md#確定した契約の支払いの記録の訂正40) 8 | #49（変更は #40 の中で実施）、PR #46 |
| [変更を受け付けない理由の表示](../../openspec/specs/recorded-payment-corrections/spec.md#requirement-変更を受け付けない理由の表示) | `IntegratedFinance.swift`（`FinanceError.linkedToPayment`、`.refunded` の `errorDescription`）、`FinanceUseCases.swift`（`updateManual` の `throw`）、`Store.swift`（`delete(id:)` の `throw`） | `RecordedPaymentTests.testTheInterestOfAnInstallmentPaymentAndARefundedTransactionAreLocked`（`FinanceError.linkedToPayment`・`.refunded`） | テストなし（画面の前段で操作を出さないため、UI からは起こせない） | なし | #40、PR #46 |

## registration-entry-points

原本: [`openspec/specs/registration-entry-points/spec.md`](../../openspec/specs/registration-entry-points/spec.md)。由来はすべて unify-registration-entry（Issue #20、PR #28）。

| 要件 | 実装 | 単体テスト | UI テスト | 実機確認 | 由来 |
|---|---|---|---|---|---|
| [管理タブからのすぐ登録](../../openspec/specs/registration-entry-points/spec.md#requirement-管理タブからのすぐ登録) | `FinanceHubView.swift`（`MenuView` の `Section("すぐ登録")`）、`KakeiboViewModel.swift`（`RegistrationRoute`、`registration`）、`ContentView.swift`（`.sheet(item: $model.registration)`） | テストなし | `RegistrationEntryUITests.testQuickRegisterRowsOpenEachEditorFromManagementAndCancelBack` | [初回入口と管理](../device-validation.md#初回入口と管理) 8 | #20、PR #28 |
| [ホームと管理タブの「＋」メニュー](../../openspec/specs/registration-entry-points/spec.md#requirement-ホームと管理タブのメニュー) | `FinanceHubView.swift`（`RegistrationMenu`）、`ContentView.swift`（`AnalyticsView` と `MenuView` の `toolbar`） | テストなし | `RegistrationEntryUITests.testPlusMenuOnHomeOpensTheEditorInPlace`、`RegistrationEntryUITests.testPlusMenuOnManagementOpensTheEditorInPlace`、`RegistrationEntryUITests.testSavingFromTheHomePlusMenuReturnsHomeAndListsTheContract` | [初回入口と管理](../device-validation.md#初回入口と管理) 8、10 | #20、PR #28 |
| [初回案内からの分割払い](../../openspec/specs/registration-entry-points/spec.md#requirement-初回案内からの分割払い) | `ContentView.swift`（`FreshStartView` の「分割払いを登録」、`addInstallment` で `completeWelcome()` と `.installment`） | テストなし | `RegistrationEntryUITests.testWelcomeInstallmentOpensTheEditorAndDoesNotSwitchTabs` | [初回入口と管理](../device-validation.md#初回入口と管理) 9 | #20、PR #28 |
| [契約一覧の種類による絞り込み](../../openspec/specs/registration-entry-points/spec.md#requirement-契約一覧の種類による絞り込み) | `ContractFilter.swift`（`ContractFilter`、`includes`、`apply`）、`PersonalKakeibo/Presentation/FinanceContractsView.swift`（`kindGroups`、`monthlyTotal(model.finance.contracts)`、「該当する契約はありません。」と種類別の登録ボタン） | `ContractFilterTests.testEveryKindBelongsToExactlyOneSpecificFilter`、`ContractFilterTests.testGroupsMatchTheContractList`、`ContractFilterTests.testApplyKeepsOnlyTheSelectedKindsInOrder` | `RegistrationEntryUITests.testFilterNarrowsTheListButNotTheTotalAndInstallmentRowShowsWhatIsLeft` | [初回入口と管理](../device-validation.md#初回入口と管理) 10 | #20、PR #28 |
| [分割払いの行の要点表示](../../openspec/specs/registration-entry-points/spec.md#requirement-分割払いの行の要点表示) | `FinanceContractsView.swift`（`installmentSummary`: 「残り\(n)回・次回 …」「取消」「完了」） | テストなし | `RegistrationEntryUITests.testFilterNarrowsTheListButNotTheTotalAndInstallmentRowShowsWhatIsLeft` | [初回入口と管理](../device-validation.md#初回入口と管理) 10 | #20、PR #28 |
| [管理メニューの名称](../../openspec/specs/registration-entry-points/spec.md#requirement-管理メニューの名称) | `FinanceHubView.swift`（`MenuView` の `NavigationLink("サブスク・分割払い・保険", …)`） | テストなし | `FreshStartNavigationUITests.testSavedEditorsAndHome`、`FreshStartNavigationUITests.testWelcomeActionsAndManagementNavigation` | [初回入口と管理](../device-validation.md#初回入口と管理) 4 | #20、PR #28 |

## repository-release-workflow

原本: [`openspec/specs/repository-release-workflow/spec.md`](../../openspec/specs/repository-release-workflow/spec.md)。運用の要件で、アプリのコードとテストはない。満たす成果物と、その記録を挙げる。

| 要件 | 実装 | 単体テスト | UI テスト | 実機確認 | 由来 |
|---|---|---|---|---|---|
| [Reproducible prototype baseline](../../openspec/specs/repository-release-workflow/spec.md#requirement-reproducible-prototype-baseline) | 注釈付きタグ `v0.1.0`（`5dfca63`）、`CHANGELOG.md`（[0.1.0]）、`.gitignore`、`Config/Signing.xcconfig`（Team ID は空）、[検証記録](../validation.md#v010-基準点の検証2026-11-27) | テストなし（運用要件） | テストなし | 該当なし | stabilize-release-workflow（Issue なし） |
| [Traceable change review](../../openspec/specs/repository-release-workflow/spec.md#requirement-traceable-change-review) | `CONTRIBUTING.md`、`.github/pull_request_template.md`（関連 Issue、変更内容と設計意図、受け入れ条件と検証結果、未検証の項目、AI の利用）、`.github/ISSUE_TEMPLATE/bug.yml`・`feature.yml`、`docs/decisions/0003-release-and-development-workflow.md` | テストなし（運用要件） | テストなし | 該当なし | stabilize-release-workflow（Issue なし） |
| [Visible automated checks](../../openspec/specs/repository-release-workflow/spec.md#requirement-visible-automated-checks) | `.github/workflows/ci.yml`（`verify`: `swift test` と署名なしの Simulator ビルド。`ui-tests-shard` と集約ジョブ `ui-tests`）。タグ作成・配布の手順はない | テストなし（CI そのものが検査） | テストなし | 該当なし | stabilize-release-workflow、add-ui-test-ci で MODIFIED（#19、PR #24。シャード分割は #35、PR #36） |
| [Discoverable release evidence](../../openspec/specs/repository-release-workflow/spec.md#requirement-discoverable-release-evidence) | `README.md`、`CHANGELOG.md`（リリース済みと [Unreleased] の区別。計画は `CONTRIBUTING.md` の「バージョン計画」）、[検証記録](../validation.md) | テストなし（運用要件） | テストなし | 該当なし | stabilize-release-workflow（Issue なし） |
| [マージ前の実機確認](../../openspec/specs/repository-release-workflow/spec.md#requirement-マージ前の実機確認) | GitHub の ruleset `main protection`（リポジトリ外の設定。[検証記録](../validation.md#main-の保護2026-11-29) に id 28357613 と内容）、`CONTRIBUTING.md`（`device-verified` を付ける `gh api …/statuses/$sha` の手順） | テストなし（運用要件） | テストなし | 該当なし | add-ui-test-ci（#19、PR #24、記録は PR #30） |
| [実機確認の記録](../../openspec/specs/repository-release-workflow/spec.md#requirement-実機確認の記録) | `.github/pull_request_template.md`（「受け入れ条件と検証結果」「未検証の項目」）、`CONTRIBUTING.md` | テストなし（運用要件） | テストなし | 該当なし | add-ui-test-ci（#19、PR #24） |

## subscription-quick-registration

原本: [`openspec/specs/subscription-quick-registration/spec.md`](../../openspec/specs/subscription-quick-registration/spec.md)。由来はすべて quick-subscription-registration（Issue #22、PR #31）。

| 要件 | 実装 | 単体テスト | UI テスト | 実機確認 | 由来 |
|---|---|---|---|---|---|
| [サブスクの最小項目による登録](../../openspec/specs/subscription-quick-registration/spec.md#requirement-サブスクの最小項目による登録) | `SubscriptionQuickView.swift`（`SubscriptionQuickView` の 4 項目、`amountFocused` の初回フォーカス、`save`）、`PersonalKakeibo/Domain/QuickSubscription.swift`（`QuickSubscription.Cycle`、`makeContract`） | `QuickSubscriptionTests.testFourFieldsBecomeAnActiveFixedMonthlySubscription`、`QuickSubscriptionTests.testRejectsAnAmountBelowOneYenAndABlankName` | `SubscriptionQuickUITests.testFourFieldsAreEnoughToSave`、`SubscriptionQuickUITests.testYearlyCycleIsSaved`、`SubscriptionQuickUITests.testMissingAmountIsRejectedAndNothingIsSaved` | [サブスクの簡易登録（#22）](../device-validation.md#サブスクの簡易登録22) 1、2 | #22、PR #31 |
| [簡易入力で補う既定値](../../openspec/specs/subscription-quick-registration/spec.md#requirement-簡易入力で補う既定値) | `QuickSubscription.swift`（`makeContract`、`defaultCategory`）、`DevicePreferences.swift`（`lastContractCategory`、`setLastContractCategory`）、`FinanceViewModel.swift`（`saveContract` で記録） | `QuickSubscriptionTests.testFourFieldsBecomeAnActiveFixedMonthlySubscription`、`QuickSubscriptionTests.testYearlyCycleUsesAOneYearInterval`、`QuickSubscriptionTests.testTheContractFromTheQuickFormPassesTheFinanceValidation`、`QuickSubscriptionTests.testDefaultCategoryPrefersTheLastUsedOneThatIsStillUsable`、`QuickSubscriptionTests.testDefaultCategoryFallsBackToTheFirstUsableExpenseCategoryInUserOrder`、`LastContractCategoryTests.testTheCategoryOfTheLastSavedContractIsRememberedAcrossLaunches`、`LastContractCategoryTests.testAnArchivedLastCategoryFallsBackToTheFirstExpenseCategory` | `SubscriptionQuickUITests.testDetailsAreFoldedByDefaultAndCarryTheCategoryOverToTheNextForm` | [サブスクの簡易登録（#22）](../device-validation.md#サブスクの簡易登録22) 4 | #22、PR #31 |
| [詳細項目の開示](../../openspec/specs/subscription-quick-registration/spec.md#requirement-詳細項目の開示) | `SubscriptionQuickView.swift`（「詳細」の開閉と `Section("詳細")`、`save` での反映）、`FinanceContractsView.swift`（`ContractEditorView`: 「契約を追加」と既存の編集は全項目） | テストなし | `SubscriptionQuickUITests.testDetailsAreFoldedByDefaultAndCarryTheCategoryOverToTheNextForm`、`SubscriptionServiceSelectionUITests.testBReplacementPreservesContractFieldsAndSavesOriginalName`（全項目の画面）。既存契約の編集画面の全項目はテストなし | [サブスクの簡易登録（#22）](../device-validation.md#サブスクの簡易登録22) 4、5、6 | #22、PR #31 |
| [サービス選択との連携](../../openspec/specs/subscription-quick-registration/spec.md#requirement-サービス選択との連携) | `SubscriptionQuickView.swift`（「サービスから選ぶ」、`nameFocused`・`amountFocused` の移動）、`PersonalKakeibo/Presentation/SubscriptionServicePickerView.swift`（`SubscriptionServicePickerView`） | テストなし | `SubscriptionQuickUITests.testChoosingAServiceMovesFocusToTheAmount`、`SubscriptionQuickUITests.testManualEntryMovesFocusToTheName` | [サブスクの簡易登録（#22）](../device-validation.md#サブスクの簡易登録22) 3 | #22、PR #31 |

## subscription-service-selection

原本: [`openspec/specs/subscription-service-selection/spec.md`](../../openspec/specs/subscription-service-selection/spec.md)。由来はすべて add-subscription-service-picker（Issue なし、`v0.1.0`）。

| 要件 | 実装 | 単体テスト | UI テスト | 実機確認 | 由来 |
|---|---|---|---|---|---|
| [新規サブスクリプションのサービス選択](../../openspec/specs/subscription-service-selection/spec.md#requirement-新規サブスクリプションのサービス選択) | `SubscriptionServicePickerView.swift`（`SubscriptionServicePickerView`、`SubscriptionServiceGroup`）、`FinanceContractsView.swift`（`ContractEditorView` の `existing == nil && value.kind == .subscription`）、`SubscriptionQuickView.swift`（「サービスから選ぶ」） | テストなし | `SubscriptionServiceSelectionUITests.testAWelcomeCatalogVisibilityAndCancelledCreation`、`SubscriptionServiceSelectionUITests.testCManualNameSameSelectionAndKindChanges`、`SubscriptionServiceSelectionUITests.testLargeTextCatalog` | [サブスクリプションのサービス名選択](../device-validation.md#サブスクリプションのサービス名選択) 1、2、5 | Issue なし |
| [サービス名だけを反映する](../../openspec/specs/subscription-service-selection/spec.md#requirement-サービス名だけを反映する) | `SubscriptionServicePickerView.swift`（`name` の `Binding` だけを受け取る、`select`、`apply`） | テストなし | `SubscriptionServiceSelectionUITests.testBReplacementPreservesContractFieldsAndSavesOriginalName` | [サブスクリプションのサービス名選択](../device-validation.md#サブスクリプションのサービス名選択) 3、4 | Issue なし |
| [入力済みの名前を保護する](../../openspec/specs/subscription-service-selection/spec.md#requirement-入力済みの名前を保護する) | `SubscriptionServicePickerView.swift`（`select` の判定、`alert("サービス名を置き換えますか？")` の「置き換える」） | テストなし | `SubscriptionServiceSelectionUITests.testBReplacementPreservesContractFieldsAndSavesOriginalName`、`SubscriptionServiceSelectionUITests.testCManualNameSameSelectionAndKindChanges` | [サブスクリプションのサービス名選択](../device-validation.md#サブスクリプションのサービス名選択) 4 | Issue なし |
| [手入力と候補選択のキャンセル](../../openspec/specs/subscription-service-selection/spec.md#requirement-手入力と候補選択のキャンセル) | `SubscriptionServicePickerView.swift`（「その他・手入力」と `dismiss()`） | テストなし | `SubscriptionServiceSelectionUITests.testAWelcomeCatalogVisibilityAndCancelledCreation`、`SubscriptionServiceSelectionUITests.testCManualNameSameSelectionAndKindChanges` | [サブスクリプションのサービス名選択](../device-validation.md#サブスクリプションのサービス名選択) 5 | Issue なし |
| [端末内で使える候補一覧](../../openspec/specs/subscription-service-selection/spec.md#requirement-端末内で使える候補一覧) | `SubscriptionServicePickerView.swift`（`SubscriptionService.catalog` の静的定義。通信・料金・周期の項目なし） | テストなし | テストなし（通信できない状態の自動テストはない） | [サブスクリプションのサービス名選択](../device-validation.md#サブスクリプションのサービス名選択) 7 | Issue なし |
| [既存の保存動作との互換性](../../openspec/specs/subscription-service-selection/spec.md#requirement-既存の保存動作との互換性) | `SubscriptionServicePickerView.swift`（保存処理を持たない）、`FinanceContractsView.swift`（`ContractEditorView` の保存）、`FinanceUseCases.swift`（`saveContract`、`apply`） | `FreshStartTests.testNewContractAndAssetDoNotPartiallySaveOnFailure`（保存失敗の巻き戻し。候補選択に固有ではない） | `SubscriptionServiceSelectionUITests.testAWelcomeCatalogVisibilityAndCancelledCreation`、`SubscriptionServiceSelectionUITests.testBReplacementPreservesContractFieldsAndSavesOriginalName`、`PersistentLaunchUITests.testSubscriptionPickedFromCatalogSurvivesRestart`（CI 外） | [サブスクリプションのサービス名選択](../device-validation.md#サブスクリプションのサービス名選択) 6 | Issue なし |

## ui-test-automation

原本: [`openspec/specs/ui-test-automation/spec.md`](../../openspec/specs/ui-test-automation/spec.md)。由来はすべて add-ui-test-ci（Issue #19、PR #24。シャード分割は #35、PR #36）。

| 要件 | 実装 | 単体テスト | UI テスト | 実機確認 | 由来 |
|---|---|---|---|---|---|
| [テスト専用の起動シナリオ](../../openspec/specs/ui-test-automation/spec.md#requirement-テスト専用の起動シナリオ) | `PersonalKakeibo/App/PersonalKakeiboApp.swift`（`PersonalKakeiboApp.start`）、`PersonalKakeibo/Infrastructure/UITestScenario.swift`（`argumentKey`、`requestedName`、`makeStore`（`isStoredInMemoryOnly: true`、`cloudKitDatabase: .none`）、`isolatedDefaults`、`Failure.unknown`） | `UITestScenarioTests.testUnknownScenarioFailsWithoutCreatingData`、`UITestScenarioTests.testNoScenarioIsRequestedWithoutTheLaunchArgument`、`UITestScenarioTests.testIsolatedDefaultsCarryOnlyTheWelcomeFlag` | シナリオで起動する CI 対象の全クラス | [CI が除外した UI テストの実行](../device-validation.md#ci-が除外した-ui-テストの実行)（引数なしの起動） | #19、PR #24 |
| [シナリオの初期データ](../../openspec/specs/ui-test-automation/spec.md#requirement-シナリオの初期データ) | `UITestScenario.swift`（`populate`、`accounts`、`withContracts`、`withRecordedPayments`、`months(_:from:)`） | `UITestScenarioTests.testEmptyHasOnlyTheSeededCategories`、`UITestScenarioTests.testAccountsOnlyHasAPayerAndALiabilityAccountAndNothingElse`、`UITestScenarioTests.testWithContractsHasNoMissingOrDuplicateMonthsOnAnyRunDate` | テストなし（`withRecordedPayments` は要件にないシナリオで、単体テストもない） | 該当なし | #19、PR #24 |
| [CI での UI テストの実行](../../openspec/specs/ui-test-automation/spec.md#requirement-ci-での-ui-テストの実行) | `.github/workflows/ci.yml`（`ui-tests-shard` の `-retry-tests-on-failure -test-iterations 2`、`-resultBundlePath`、`actions/upload-artifact` の `if: always()`、集約ジョブ `ui-tests`） | テストなし（CI の構成。結果は[検証記録](../validation.md#ui-テストの-ci-実行add-ui-test-cipr-24)） | テストなし | 該当なし | #19、PR #24。#35、PR #36 |
| [主要画面のアクセシビリティ監査](../../openspec/specs/ui-test-automation/spec.md#requirement-主要画面のアクセシビリティ監査) | `Tests/UITests/AccessibilityAuditUITests.swift`（`audit(tab:)`、既知の指摘の台帳 `knownIssues`、`Baseline`） | テストなし | `AccessibilityAuditUITests.testEntryTab`、`testHistoryTab`、`testHomeTab`、`testManagementTab`、`testSettingsTab` | [アクセントカラー（#25）](../device-validation.md#アクセントカラー25) 1〜4 | #19、PR #24。台帳は #25 |
| [CI で実行しない UI テストの明示](../../openspec/specs/ui-test-automation/spec.md#requirement-ci-で実行しない-ui-テストの明示) | `Tests/UITests/README.md`（除外の 4 クラスの表）、`.github/workflows/ci.yml`（除外のコメント）、`scripts/check-ui-test-classes.sh`（どのシャードにも除外にも入らないクラスで失敗） | テストなし（`check-ui-test-classes.sh` が CI で一覧の整合を検査） | `PersistentLaunchUITests`、`QuickExpenseUITests`、`WidgetRegistrationUITests`、`InlineWidgetDisabledButtonsUITests`（すべて CI 外） | [CI が除外した UI テストの実行](../device-validation.md#ci-が除外した-ui-テストの実行) | #19、PR #24。#35、PR #36 |

## 既知の欠落と食い違い

### 自動テストのない要件

単体テストと UI テストのどちらもない要件:

| 機能 | 要件 | 補足 |
|---|---|---|
| app-navigation | 設定ボタンの操作性 | 歯車がなく、実装もない（[矛盾](#app-navigation-の矛盾)） |
| app-navigation | 独立したメニュータブ | 置換済み。後継の「管理」タブは UI テストあり |
| bonus-payments | ボーナス払いの表示 | 残額の計算だけ分割払いと共通のテストがある |
| subscription-service-selection | 端末内で使える候補一覧 | 実機確認の手順 7 だけ |
| ui-test-automation | CI での UI テストの実行 | CI の構成。検証記録だけ |
| repository-release-workflow | 6 件すべて | 運用要件。GitHub の設定と記録で確認する |

一部だけ自動テストがある要件:

- bonus-payments の 9 件は、どれも UI テストがない（登録画面のボーナス入力、詳細の印、条件変更の案内）。実機確認の節もない。
- installment-payments の「支払予定の金額と端数」「登録時の記帳と集計への反映」「支払確認での内訳」「残り回数と残額の表示」「分割払いの取消」「一括の繰上返済」「残りの条件の変更」「保存形式の移行と互換性」「実質家計簿への反映」は、UI テストがない。実機確認の節も、#21・#43 以外はない。
- installment-payments の「詳細項目の開示」は、詳細のエラーで自動的に開く挙動のテストがない。「月々の支払額の目安の即時表示」は、ボーナス指定時の表示のテストがない。
- monthly-commitment-overview の「予算に対する固定的な支払いの割合」は、「予算を超えています」の UI テストがない（[検証記録](../validation.md#ホームの予算と固定的な支払いのカード23pr-342026-11-30) にも記載）。
- number-field-units の「項目名と単位の読み上げ」は、最大の文字サイズのテストがない。「入力の挙動の維持」は、分割払いの保存値の確認が要確認。
- history-contract-payments の「絞り込み中の支払い行」は、ジャンルの絞り込みのテストがない（節約可能のみある）。「履歴の支払い行の操作」は、VoiceOver の「表示専用です」のテストがない。
- recorded-payment-corrections の「支払日の変更と記録済みの期間」「変更を受け付けない理由の表示」は、UI テストがない。
- app-navigation の「通知からリマインダーを直接表示」は、UI テストがない（通知の実配信は実機だけ）。
- fresh-start の「作成失敗時の保護」は、UI テストが初回入口からではなく管理からの入力で確認している。
- legacy-import-retirement の「旧 LifeCost 読込の停止」は、機能の不在を UI の 1 か所（「旧アプリを読み込む」がない）でしか確認していない。
- subscription-service-selection の「既存の保存動作との互換性」は、候補選択の後の保存失敗に固有のテストがない。
- ui-test-automation の「シナリオの初期データ」は、要件にない 4 つ目のシナリオ `withRecordedPayments`（`RecordedPaymentUITests`・`HistoryPaymentsUITests` が使う）を持ち、その初期データの単体テストがない。

### app-navigation の矛盾

[`openspec/specs/app-navigation/spec.md`](../../openspec/specs/app-navigation/spec.md) は、追加の順に要件を積み、古い要件を REMOVED にしなかった。そのため、同じ画面について両立しない要件が並ぶ。

| 要件 | 本文の構成 | 現行のコード | 追加した変更 |
|---|---|---|---|
| 独立したメニュータブ | 「メニュー」タブ。設定への入口をメニューに置く | 「メニュー」タブはない | fresh-start-menu-and-product-readiness |
| 関連管理項目と設定への移動 | メニューに設定への入口 | 設定はタブ（tag 4）。管理に設定の入口はない | 同上。unify-registration-entry で MODIFIED（設定の記述は残った） |
| 独立した管理タブ | 「入力」「履歴」「ホーム」「リマインダー」「管理」の 5 タブ | 「リマインダー」タブはなく、「設定」タブがある | separate-management-settings-entry。unify-registration-entry で MODIFIED（5 タブの構成は残った） |
| 管理一覧と設定入口の分離 | 管理一覧は 4 項目。設定は右上の歯車 | 「すぐ登録」3 項目と 5 項目（リマインダーを含む）。右上は `RegistrationMenu` | separate-management-settings-entry。unify-registration-entry で MODIFIED（歯車の記述は残った） |
| 設定ボタンの操作性 | 歯車は 44pt 以上、名前「設定」 | 歯車はない | separate-management-settings-entry |
| 設定を含む5つの主要タブ | 「入力」「履歴」「ホーム」「管理」「設定」。歯車を出さない | 一致 | make-settings-tab-and-clarify-management |
| 管理内のリマインダー | 管理にリマインダーの入口 | 一致 | make-settings-tab-and-clarify-management |

- 現行のコード（`ContentView.swift`（`ContentView`）、`FinanceHubView.swift`（`MenuView`））と UI テスト（`FreshStartNavigationUITests.testWelcomeActionsAndManagementNavigation` は「リマインダー」タブと管理の「設定」ボタンが**ない**ことを確かめる）は、「設定を含む5つの主要タブ」と「管理内のリマインダー」に従う。
- 作り直すときは、現行のコードの構成に合わせる。矛盾の解消は OpenSpec の変更（矛盾する要件の REMOVED または MODIFIED）で行う。この資料では要件を書き換えない。

### 要件の文言とコードの差

要件の例示とコードの文言・範囲が異なる箇所。コードの値を正とする。

| 機能・要件 | 要件の記載 | コード | 定義の場所 |
|---|---|---|---|
| recorded-payment-corrections・変更を受け付けない理由の表示 | 「この取引は分割払い・ローンの支払いの記録です」 | 「この取引は、分割払い・ローンの支払いの記録です。管理の「支払予定」から変更してください。」 | `IntegratedFinance.swift`（`FinanceError.linkedToPayment`） |
| recorded-payment-corrections・履歴での特別な記録の変更不可 | 返金: 「返金の記録があるため、変更できません」 | 編集画面は「返金の記録があるため、変更できません。」。前段をすり抜けたときのエラーは「返金の記録があるため、変更・削除できません。」 | `ContentView.swift`（`EditTransactionView.lockedReason`）、`IntegratedFinance.swift`（`FinanceError.refunded`） |
| installment-payments・月々の支払額の目安の即時表示 | 「1回目・2回目 33,333円、最終回 33,334円」 | 「1〜2回目 33,333円・最終回 33,334円」（2 回のときは「1回目」、全回同額は「毎回 …」） | `InstallmentViews.swift`（`InstallmentRegisterView.estimate`） |
| installment-payments・所有物としての登録の入力項目 | 合計（年 × 12 + 月）が 1〜1,200 か月 | 加えて、年は 100 以下、月は 0〜11（「使用予定の月は、0〜11で入力してください。」） | `InstallmentViews.swift`（`usefulTotalMonths`、`assetProblem`） |
| number-field-units・数値の入力欄の項目名と単位 | 期間の単位は「か月」 | 使用予定は「年」と「か月」の 2 欄（単位「年」が加わった） | `InstallmentViews.swift`（`UnitField(title: "使用予定（年）", unit: "年", …)`） |
| ui-test-automation・シナリオの初期データ | シナリオは 3 つ | 4 つ（`withRecordedPayments` を追加） | `UITestScenario.swift`（`UITestScenario`） |
| history-contract-payments・履歴の支払予定 | 節の名前「支払予定」 | 見出しは「支払予定（総支出に含みません）」 | `ContentView.swift`（`HistoryView.body`） |
| fresh-start・空の家計簿向け初回入口 | 判定は取引・口座・契約・所有物 | 加えて予算、ジャンル別予算、繰り返し収支とその処理、取込履歴、支払予定、修理費、返金、口座の記帳も空であること | `KakeiboViewModel.swift`（`shouldShowWelcome`） |

### 未解決の Issue と未マージの PR

2026-12-03 に `gh issue list`・`gh pr list` で確認した状態。

| 番号 | 状態 | 内容 | 関係する要件・箇所 |
|---|---|---|---|
| #25 | Issue OPEN | アクセシビリティ監査の指摘（コントラスト・Dynamic Type）の調査と解消。アクセントカラーは PR #38 でマージ済み。台帳は `AccessibilityAuditUITests.knownIssues` | ui-test-automation・主要画面のアクセシビリティ監査 |
| #54 | PR OPEN（未マージ） | 最大の文字サイズで、ホームのカードの金額とジャンルのボタンを読みやすくする（#25） | monthly-commitment-overview、`CommitmentCard`、`CategoryButtons` |
| #53 | Issue OPEN、PR なし | 最大の文字サイズで、入力タブの日付と支払元の行が狭い列に押し込まれる | 要件なし（`EntryView`）。#25 の調査で判明 |
| #51 | Issue OPEN | 小さい iPhone で、分割払いの登録画面の下部がキーボードに隠れて操作できない | installment-payments（登録画面の 4 件） |
| #52 | PR OPEN（未マージ） | #51 の修正（キーボードを閉じられるようにする） | 同上。[検証記録](../validation.md) では iPhone 17e の Simulator で `InstallmentRegistrationUITests.testCancellingAccountCreationCreatesNothing`・`testRegistrationIsBlockedUntilAccountsExist` がフォームの下端に届かず失敗した（原因は未特定） |
| 起票なし | — | 変更した日より前に未確定の予定が残っている状態で契約の支払日などを変えると、保存が「金額、日付、または関連するデータを確認してください。」で拒否される（[検証記録](../validation.md) の #40〜#49 の節「直していない既存の問題」） | recorded-payment-corrections・支払日の変更と記録済みの期間。`FinanceUseCases.saveContract` は `effectiveFrom` 以降の未確定の予定だけを取り消す |
| #35 | Issue OPEN | CI の UI テストの並列化。PR #36 はマージ済み。実行時間の短縮は未確認 | ui-test-automation・CI での UI テストの実行 |
| #5、#6 | Issue OPEN | 分割払い・ボーナス払い。実機の確認まで閉じない | installment-payments、bonus-payments |
| #19、#9 | Issue OPEN | UI テストの CI 実行と実機確認の必須化、UI テストの記録 | ui-test-automation、repository-release-workflow |
| #7、#8、#10、#11 | Issue OPEN | 簡易登録の高速化（v0.4.0）、品質検証と正式リリース（v1.0.0）、Xcode 26.6 の扱い、Team ID の分離（署名付きビルドが未検証） | 機能の要件としては未定義（#10・#11 は 10-build-test-ci-release の範囲） |

### 実機確認の記録の欠落

[検証記録](../validation.md) は、次の実機確認について、管理者の完了の報告だけを記録し、端末・OS・確認した手順を**未記録**としている: #20（PR #28）、#21・#22（PR #29・#31）、#23・#32（PR #33・#34）、#40・#41・#43（PR #45〜#47）、CI 外の 4 クラス（add-ui-test-ci のタスク 6.1）。分割払い（#5）とボーナス払い（#6）は、実機確認の節がなく、画面は未検証。

## 未確定・コードから読めない事項

- GitHub の ruleset `main protection` と、ブランチ保護の現在の設定は、リポジトリの外にある。この文書は [検証記録](../validation.md#main-の保護2026-11-29) の記載だけに基づく。
- 実機確認で、`docs/device-validation.md` の各手順を実際に行ったかどうかは、記録がなく分からない（[実機確認の記録の欠落](#実機確認の記録の欠落)）。
- 支払日の変更の保存が拒否される原因は未特定。`FinanceUseCases.saveContract` は `effectiveFrom` より前の未確定の予定を取り消さない。[推測] 新旧の系列の予定が同時に残り、`FinanceRules.validate` が `FinanceError.invalid` を投げる可能性がある。
- `v0.1.0` 以前の 4 つの変更（サービス選択、初回入口、設定タブ、管理と設定の分離）は、Issue と PR を持たない。対応する実装のコミットは、履歴の作り直しで特定できない。
- number-field-units の「入力の挙動の維持」について、分割払いの登録で保存された購入額に単位の文字が含まれないことを直接確かめるテストがあるかは要確認（`InstallmentUseCaseTests` は Application 層の入力から始まり、画面の欄を通らない）。
- 要件見出しへのリンクのアンカーは GitHub の見出しの規則（記号を除き、空白をハイフンにする）で作った。表示環境によってはファイルの先頭が開く。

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
- [09-errors-and-messages.md](09-errors-and-messages.md)
- [10-build-test-ci-release.md](10-build-test-ci-release.md)
