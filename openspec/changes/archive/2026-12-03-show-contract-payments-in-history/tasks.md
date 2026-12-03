# Tasks

## 1. Domain

- [x] 1.1 `FinanceRules.historyPayments(payments:contracts:accounts:postings:month:)` を追加し、未確定（全種類）と記録済みの分割払い・ローンの行を、日付順で返す。月の判定（未確定は期日、記録済みは精算の日付）、サブスクの記録済みを含めないこと、スキップ・取り消し済みを含めないこと、利息のあり・なし、精算の記録が見つからない場合を、`Tests/PersonalKakeiboDomainTests/` のテストで確認し、`swift test --filter PersonalKakeiboDomainTests` が成功する

## 2. 画面

- [x] 2.1 `HistoryView` に、「支払予定」の節（未確定、集計に入らない旨の見出し、「未確定」の印、行から管理の「支払予定」への遷移）を追加する。`withContracts` のシナリオに、今月が期日の分割払いを足し、UI テストで、節・行の内容・遷移・総支出が変わらないことを確認し、`xcodebuild test` が成功する
- [x] 2.2 `HistoryView` の取引の一覧に、記録済みの分割払い・ローンの支払い行（表示専用、内訳、利息の注記）を足す。ジャンル・節約可能の絞り込み中は、節と行を出さない。UI テストで、利息のない記録の行、絞り込み中の非表示を確認し、`xcodebuild test` が成功する
- [x] 2.3 管理の「支払予定」の「処理済み」に、記録済みの支払いの額と実際の日付を足す。UI テストで確認し、`xcodebuild test` が成功する

## 3. 実機確認と記録

- [x] 3.1 PR のブランチを実機にインストールし、実際の分割払い（Issue #41 の報告の状況）で、履歴に、未確定の予定（期日・額・支払元）と、記録済みの支払い（日付・額・内訳）が出ること、当月の総支出が変わらないこと、絞り込み中に出ないこと、未確定の行から「支払予定」へ移れること、最大の文字サイズと VoiceOver での表示を確認する。結果を PR に記録し、先頭コミットに `device-verified` を付ける（結果の記録: [docs/validation.md](../../../../docs/validation.md)。実機は「実機確認完了」の報告のみで、端末・OS・確認項目は未記録）

## Workflow follow-up

- PR は CI と `device-verified` の成功後にマージする。
- マージ後、この変更をアーカイブする。
