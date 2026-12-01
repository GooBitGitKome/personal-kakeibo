# Tasks

## 1. Domain / Application

- [ ] 1.1 取引が支払いに結びついているかと、その契約の種類から、編集可否（全項目・ジャンルとメモのみ）と取り消し可否を返す Domain の関数を追加する。分割払い、ローン、サブスク、結びつきなし、返金あり、の各ケースのテストを `Tests/PersonalKakeiboDomainTests/` に追加し、`swift test --filter PersonalKakeiboDomainTests` が成功する
- [ ] 1.2 `FinanceUseCases.updateManual` の一律の拒否を、1.1 の判定に置き換える。サブスクの支払いの取引で、日付・金額を変えたとき、口座の記録の日付・額と `actualAmount` が更新され、`dueDate`・`status` が変わらないこと、分割払い・ローンの取引で金額・日付を変えると `FinanceError.linkedToPayment` になりジャンル・メモは変えられることを、`Tests/` のテストで確認し、`swift test` が成功する
- [ ] 1.3 `FinanceUseCases.revertRecordedPayment(paymentId:to:)` を追加する。`.pending` と `.skipped` のそれぞれで、取引・口座の記録が消え、`actualAmount`・`transactionId` が nil になり、`FinanceRules.validate` が通ること、分割払い・ローンの支払いは拒否されること、保存に失敗したら何も変わらないことを、`swift test` のテストで確認する
- [ ] 1.4 `FinanceError.linkedToPayment` と、その文言を追加する。`Store.delete(id:)` の `conflict` の文言が、結びつきの原因（支払い・返金）を示すようにし、`Tests/PersistenceTests/` で確認し、`swift test` が成功する

## 2. 画面

- [ ] 2.1 `EditTransactionView` で、分割払い・ローンの利息の取引の金額と日付を読み取り専用にして理由を表示し、サブスクの支払いの取引は、全項目を編集できる。`withContracts` のシナリオに記録済みのサブスクの支払いと分割払いの利息の取引を足し、UI テストで、日付の変更の保存と、読み取り専用の表示を確認し、`xcodebuild test` が成功する
- [ ] 2.2 `HistoryView` の削除を、結びついた取引では、「未確定に戻す」「スキップにする」「キャンセル」の確認にする（自動記録・スキップの注意書きを含む）。分割払い・ローンの利息の取引と、返金が付いた取引は、理由を表示する。UI テストで、未確定に戻す・スキップにする・拒否の各表示を確認し、`xcodebuild test` が成功する

## 3. 実機確認と記録

- [ ] 3.1 PR のブランチを実機にインストールし、Issue #40 の再現手順（確定したサブスクの取引の日付変更、削除）で、保存・取り消しできること、取り消し後の支払予定の表示（未確定・スキップ）、自動記録の契約で「未確定に戻す」が次の起動で再び記録されること、分割払いの利息の取引の表示を確認する。結果を PR に記録し、先頭コミットに `device-verified` を付ける

## Workflow follow-up

- PR は CI と `device-verified` の成功後にマージする。
- マージ後、この変更をアーカイブする。
