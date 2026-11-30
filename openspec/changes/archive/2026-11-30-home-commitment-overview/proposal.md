# Proposal

## Why

「毎月どれだけ固定で出ていくか」「予算に対して多いか」を、ホームで確認できない。現在のコードで確認した事実は次のとおり。

- 月間予算の入力と残額は、設定タブの「月間予算」セクションの中にあり、ホームに出ない。
- サブスク等の月額換算の合計は、管理の契約一覧にしかない。ホームには、実質家計簿の表示で「契約の比較用月額」が小さく出るだけで、実家計簿の表示では見えない。
- 分割払いの今月の支払予定は、ホームの「これからの支払い」の一覧に混ざり、合計がない。

## What Changes

- ホームの先頭に「今月の予算と固定的な支払い」カードを置く（実家計簿・実質家計簿の両方）。月間予算の使用状況、サブスク等の月額換算の目安、分割・借入の今月の支払予定、今月の未確定のサブスク、固定的な支払いの予算に対する割合を示す。
- 予算が未設定のときは、割合を出さず、予算の設定への導線を出す。
- ホームからシートで月間予算を設定できる。設定タブの入力と同じ部品・検証・保存を使う。
- カードの各行から、契約・固定費の一覧（サブスクまたは分割・借入で絞り込み）へ進める。

## Capabilities

### New Capabilities
- `monthly-commitment-overview`: ホームで、月間予算の使用状況と、サブスク・分割払いなど毎月の負担の目安を確認する。

### Modified Capabilities
なし

## Impact

- 画面: `ContentView.swift`（`AnalyticsView`）、`SettingsView.swift`（月間予算の入力部品を `MonthlyBudgetEditor` に切り出す）。
- Domain: `FinanceRules.commitmentOverview`。既存の `monthlyContractTotal` とホームの `normalizedContracts` の挙動は変えない。
- 保存形式・JSON バックアップ: 変更なし。
- テスト: `FinanceRulesTests` に集計のケース。
- 前提: `add-ui-test-ci` と `unify-registration-entry`（`ContractFilter` と `contractFilter` の状態、カードからの遷移先）がマージ済みであること。
