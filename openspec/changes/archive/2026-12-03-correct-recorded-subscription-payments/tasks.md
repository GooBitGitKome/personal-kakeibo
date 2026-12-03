# Tasks

## 1. Domain / Application

- [x] 1.1 `FinanceRules.recordLink(of:payments:contracts:refunds:)` を追加し、取引の結びつき（なし／サブスクなどの支払い／分割払い・ローンの支払い／返金あり）を返す。サブスク、分割払い、ローン、結びつきなし、返金ありの各ケースを、`Tests/PersonalKakeiboDomainTests/` のテストで確認し、`swift test --filter PersonalKakeiboDomainTests` が成功する
- [x] 1.2 `FinanceError.linkedToPayment` と文言を追加し、`updateManual` の一律の拒否を、特別な記録（分割払い・ローンの支払い、返金あり）だけの拒否に置き換える。サブスクの支払いの取引は、金額・日付を変えると、口座の記録の日付・額と `actualAmount` が更新され、`dueDate`・`status`・契約・以降の予定が変わらないこと、特別な記録は拒否されることを、`Tests/` のテストで確認する。`Store.delete(id:)` の `conflict` の文言を、原因が分かるものにし、`Tests/PersistenceTests/` で確認し、`swift test` が成功する
- [x] 1.3 実装前に、`saveContract` の経路で `isOverridden` にした以降の未確定の予定が取り消される挙動と、計画の契約の保存済みの `dueDate` を `FinanceRules.validate` が契約の日付と照合しないことを、テストで確認し、結果に応じて design.md の D4 と spec の反映の扱いを更新する（確認した挙動を D4 に記録した）
- [x] 1.4 `FinanceUseCases.correctRecordedPayment(paymentId:date:amount:categoryId:memo:)` を追加する。サブスクなどでは、記録・契約の予定額と支払日・以降の未確定の予定が、訂正後の値になり、訂正した記録とそれ以前の支払いは変わらないこと、月末の丸め、`FinanceRules.validate` が通ること、保存に失敗したら何も変わらないことを確認する。分割払い・ローンでは、日付が、精算の記録・利息の取引・口座の記録でそろい、以降の未確定の予定の `dueDate` の日にちが合い、金額・内訳が変わらないこと、金額を変えようとすると拒否されることを確認し、`swift test` が成功する
- [x] 1.5 `FinanceUseCases.revertRecordedPayment(paymentId:to:)` を追加する。`.pending` と `.skipped` のそれぞれで、取引・口座の記録が消え、`actualAmount`・`transactionId` が nil になり、`FinanceRules.validate` が通ること、分割払い・ローンの支払いは拒否されること、保存に失敗したら何も変わらないことを、`swift test` のテストで確認する

- [x] 1.6 `FinanceRules.revertRefusal`・`revertStatuses`（Domain）を追加し、`Store.revertRecordedPayment` を、分割払い・ローンの精算の取り消し（精算の記録・利息の取引・口座の動きを消す、最終回なら計画を再び有効に）に広げ、保存の前に `FinanceRules.validate` を通す。`PaymentRevertTests` と `RecordedPaymentTests` で、最新の回の取り消しで残高・残りの元本が戻ること、古い回・条件変更後・計画のスキップの拒否、最終回の取り消しで計画が有効に戻ること、ローンのスキップを確認し、`swift test` が成功する（Issue #48）
- [x] 1.7 `saveContract` の新しい系列の開始を、最後に記録済み・スキップ済みの支払いの次の期間以降にする。`RecordedPaymentTests` で、10日に記録した後に支払日を15日に変えても同じ月に2件目ができないことを確認し、`swift test` が成功する（Issue #49）

## 2. 画面

- [x] 2.1 `EditTransactionView` で、特別な記録（分割払い・ローンの利息の取引、返金あり）のすべての入力と保存を無効にし、理由（と、分割払い・ローンでは、管理の「支払予定」へ移るボタン）を表示する。`HistoryView` のスワイプで、特別な記録は「削除」を出さず、分割払い・ローンでは「管理で変更」を出す。`withContracts` のシナリオに、記録済みのサブスクの支払い、記録済みの分割払い、返金の付いた取引を足し、UI テストで、グレーアウト、導線、スワイプ、サブスクの取引と結びついていない取引が編集・削除できることを確認し、`xcodebuild test` が成功する
- [x] 2.2 `HistoryView` の、サブスクなどの支払いに結びついた取引の削除を、「未確定に戻す」「スキップにする」「キャンセル」の確認にする（自動記録・スキップの注意書きを含む）。UI テストで、各選択の結果（履歴から消える、支払予定に戻る、スキップとして残る）を確認し、`xcodebuild test` が成功する
- [x] 2.3 管理の `ScheduledPaymentsView` の「処理済み」から、記録済みの支払いの書き換え画面を開く。サブスクなどは、日付・金額・ジャンル・メモと、「以降の予定の金額と支払日も変わります」の表示、「記録を取り消す」を提供する。分割払い・ローンは、日付・ジャンル・メモと、金額を変えられない理由と案内、「記録を取り消す」（計画は未確定に戻すだけ。取り消せないときは理由）を表示する。UI テストで、サブスクの日付・金額の書き換えが履歴と以降の予定に反映されること、分割払いの日付の書き換え、分割払いの金額が変更できないこと、分割払いの記録を未確定に戻せること（スキップは出ない）を確認し、`xcodebuild test` が成功する

## 3. 実機確認と記録

- [x] 3.1 PR のブランチを実機にインストールし、Issue #40 の状況（確定したサブスクの取引）で、履歴で日付・金額を変えて保存できること、管理の「支払予定」で日付・金額を書き換えて以降の予定に反映されること、分割払いの利息の取引が履歴でグレーアウトされ「管理で変更」が出ること、管理で分割払いの日付を書き換えられること、取り消し（未確定に戻す・スキップ）と、取り消し後の支払予定の表示、自動記録の契約で「未確定に戻す」が次の起動で再び記録されることを確認する。最大の文字サイズと VoiceOver での操作を確認する。結果を PR に記録し、先頭コミットに `device-verified` を付ける（結果の記録: [docs/validation.md](../../../../docs/validation.md)。実機は「実機確認完了」の報告のみで、端末・OS・確認項目は未記録）

## Workflow follow-up

- PR は CI と `device-verified` の成功後にマージする。
- マージ後、この変更をアーカイブする。
