# Tasks

## 1. Domain / Application

- [ ] 1.1 `FinanceRules.paymentLink(of:payments:contracts:)` を追加し、取引が支払いに結びついているかと、契約の種類（サブスクなど／分割払い・ローン）を返す。サブスク、分割払い、ローン、結びつきなし、返金あり、の各ケースを、`Tests/PersonalKakeiboDomainTests/` のテストで確認し、`swift test --filter PersonalKakeiboDomainTests` が成功する
- [ ] 1.2 `FinanceError.linkedToPayment` と文言を追加し、`updateManual` の一律の `invalid` の拒否を置き換える。`Store.delete(id:)` の `conflict` の文言を、結びつきの原因が分かるものにする。`Tests/` と `Tests/PersistenceTests/` で、結びついた取引の更新・削除が拒否され、取引が変わらないことを確認し、`swift test` が成功する
- [ ] 1.3 `FinanceUseCases.correctRecordedPayment(paymentId:amount:date:categoryId:memo:)` を追加する。サブスクの記録済みの支払いで、日付・金額を訂正したとき、取引・口座の記録の日付と額・`actualAmount` が更新され、`dueDate`・`status` が変わらないこと、分割払い・ローンの支払いは拒否されること、未確定・スキップの支払いは拒否されることを、`swift test` のテストで確認する
- [ ] 1.4 `FinanceUseCases.revertRecordedPayment(paymentId:to:)` を追加する。`.pending` と `.skipped` のそれぞれで、取引・口座の記録が消え、`actualAmount`・`transactionId` が nil になり、`FinanceRules.validate` が通ること、分割払い・ローンの支払いは拒否されること、保存に失敗したら何も変わらないことを、`swift test` のテストで確認する

## 2. 画面

- [ ] 2.1 `EditTransactionView` で、結びついた取引のすべての入力と保存を無効にし、理由と、管理の「支払予定」へ移るボタンを表示する。`HistoryView` のスワイプで、結びついた取引は「削除」の代わりに「管理で変更」を出す。`withContracts` のシナリオに記録済みのサブスクの支払いと分割払いの利息の取引を足し、UI テストで、グレーアウト、導線、スワイプ、結びついていない取引が従来どおり編集・削除できることを確認し、`xcodebuild test` が成功する
- [ ] 2.2 管理の `ScheduledPaymentsView` の「処理済み」から、記録済みのサブスクなどの支払いに、記録の訂正画面（日付・金額・ジャンル・メモ、「記録を取り消す」）を追加し、分割払い・ローンの行は読み取り専用の内容と理由を表示する。UI テストで、日付の訂正が履歴に反映されること、「未確定に戻す」で支払予定に戻ること、「スキップにする」で未確定に出ないこと、分割払いの行の読み取り専用の表示を確認し、`xcodebuild test` が成功する

## 3. 実機確認と記録

- [ ] 3.1 PR のブランチを実機にインストールし、Issue #40 の状況（確定したサブスクの取引）で、履歴の編集画面がグレーアウトされ、スワイプが「管理で変更」になること、管理の「支払予定」から日付・金額を訂正できること、取り消し（未確定に戻す・スキップ）と、取り消し後の支払予定の表示、自動記録の契約で「未確定に戻す」が次の起動で再び記録されること、分割払いの利息の取引の表示を確認する。最大の文字サイズと VoiceOver での操作を確認する。結果を PR に記録し、先頭コミットに `device-verified` を付ける

## Workflow follow-up

- PR は CI と `device-verified` の成功後にマージする。
- マージ後、この変更をアーカイブする。
