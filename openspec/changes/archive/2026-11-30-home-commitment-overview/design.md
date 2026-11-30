# Design

## Context

動機と変更の一覧は proposal.md、要件は specs/ を参照。

- 月額換算は `FinanceRules.monthlyContractTotal`（終了済みのみ除外。分割・借入は除外しない）と、ホームの `AnalyticsView.normalizedContracts`（分割・借入も除外）で別々に計算されている。
- 月間予算の入力と表示は `SettingsView` の中。保存は `model.setBudget`。
- `unify-registration-entry` が、`ContractFilter` と `KakeiboViewModel.contractFilter` を導入済み。管理タブへの遷移は、`selectedTab` と `managementPath` の書き換えで行う既存の方式。

## Goals / Non-Goals

**Goals:** ホームを開くだけで、予算と固定的な支払いの関係が分かる。

**Non-Goals:** 実家計簿・実質家計簿の切り替えの見直し、グラフ、予算の履歴・繰り越し、既存の2つの月額換算の統合。

## Decisions

### D1. カードの集計は、Domain の純粋関数にする
`FinanceRules.commitmentOverview(contracts:pendingPayments:month:budget:)` を追加する。返す値は、月額換算の目安（終了済み・分割払い・ローンを除く契約の `monthlyEquivalent` の合計）、分割・借入の今月の支払予定（今月が支払日の未確定の分割払い・ローンの予定額の合計）、固定的な支払いの合計、予算に対する割合（予算なしは nil）。今月の未確定のサブスクは既存の `currentMonthSubscriptions` を使う。月は選択中の月（`model.month`）に従う。
- 理由: 判定を画面に書くと、`swift test` で検証できず、既存の2か所の計算とも食い違いやすい。
- 既存の `monthlyContractTotal` とホームの `normalizedContracts` は変えない。カードは常に分割・借入を除外する。

### D2. 月間予算の入力部品を共用する
`SettingsView` の月間予算の入力と保存を `MonthlyBudgetEditor` として切り出し、設定タブとホームのシートの両方で使う。検証と保存は既存の `model.setBudget` のまま。失敗の表示は、`model.error`（ルート画面のアラート）ではなく、入力部品の中のアラート（題名・文言は同じ）にする。ルートのアラートは、シートが開いている間は、その上に出ないため。
- 代替: 設定から月間予算を削除してホームだけにする案。設定の「予算・通知」と並べて探す利用者が残るため、入口は両方とする。入力部品は1つなので重複しない。

### D3. カードからの遷移
カードの行は、`model.contractFilter` を設定してから、`selectedTab = 3`、`managementPath = [.contracts]` とする。

## Risks / Trade-offs

- [年額や変動額の契約が、月ごとの請求と合わない] → 「目安」と明記し、概算であることを表示する（spec のとおり）。
- [カードの追加で、ホームが縦に長くなる] → カードは1つにまとめ、既存のセクションの順序は変えない。
- [`SettingsView` の切り出しで、設定の月間予算の挙動が変わる] → 切り出し前後で、既存の検証・保存が同じであることを UI テストで確認する。
