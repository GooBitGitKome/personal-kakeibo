# Tasks

## 1. Domain

- [x] 1.1 `FinanceRules.commitmentOverview` を追加し、月額換算の目安（終了済み・分割払い・ローンを除く）、分割・借入の今月の支払予定、固定的な支払いの合計、予算に対する割合（予算なしは nil）を返す。`Tests/PersonalKakeiboDomainTests/FinanceRulesTests.swift` に、年額の換算、終了済みの除外、分割払いの分離、予算なし、超過の各ケースを追加し、`swift test --filter PersonalKakeiboDomainTests` が成功する

## 2. 月間予算の共用部品

- [x] 2.1 `SettingsView` の月間予算の入力と保存を `MonthlyBudgetEditor` に切り出し、設定タブで使う。UI テストで、切り出し前と同じ検証（空欄・整数でない値の拒否）と保存になっていることを確認し、`xcodebuild test` が成功する

## 3. ホームのカード

- [x] 3.1 ホーム先頭に「今月の予算と固定的な支払い」カードを追加し（実・実質の両方で表示）、`commitmentOverview` の値、予算に対する割合、超過の文言、予算未設定の導線を表示する。`withContracts` シナリオの UI テストで、予算あり・なしの表示を確認し（超過の文言は UI テストがなく、`exceedsBudget` の Domain テストと実機のみ）、`xcodebuild test` が成功する
- [x] 3.2 カードの「予算を設定」から `MonthlyBudgetEditor` をシートで開き、保存後に設定タブと同じ値になる。UI テストで、ホームでの設定と、設定タブへの反映を確認し、`xcodebuild test` が成功する
- [x] 3.3 カードの各行から、管理タブの契約一覧（サブスクまたは分割・借入で絞り込み）へ遷移する。UI テストで、遷移先の絞り込みの状態を確認し、`xcodebuild test` が成功する

## 4. 実機確認と記録

- [x] 4.1 PR のブランチを実機にインストールし、予算あり・なし・超過の表示、ホームでの予算設定と設定タブへの反映、カードの行からの遷移、実・実質の切り替えでカードが残ること、月の切り替えで値が変わることを確認する。最大の文字サイズと VoiceOver で、カードが読み上げられることを確認する。結果を PR に記録し、先頭コミットに `device-verified` を付ける（結果の記録: [docs/validation.md](../../../../docs/validation.md)。実機は「確認完了」の報告のみで、端末・OS・確認項目は未記録）

## Workflow follow-up

- PR は `add-ui-test-ci` の設定どおり、CI と `device-verified` の成功後にマージする。
- マージ後、レビューを経てこの変更をアーカイブする。
