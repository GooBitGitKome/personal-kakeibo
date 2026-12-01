# Design

## Context

動機と変更の一覧は proposal.md、要件は specs/ を参照。

- サブスクの支払いを確定すると（`FinanceUseCases.recordPayment`）、(1) `Transaction`（`source: .lifecost`）、(2) 口座の記録（`AccountPosting`、`kind: .transaction`、`eventId` は取引の id。支払元があるときだけ）、(3) 支払いの `status = .recorded`・`actualAmount`・`transactionId` が、同じ操作の中で作られる。
- 分割払い・ローンの支払いは、取引ではなく、口座の精算（`loanSettlement`: 支払元からの出金、負債口座の元金の減少。`settlementEventId`）として元金と利息が残る。取引が作られるのは、利息があるときの利息分だけ（`transactionId`、日付は精算と同じ）。
- `FinanceRules.validate` は、記録済みの支払いに `transactionId` か `settlementEventId` があること（`status == .recorded` との一致）、取引が `expense` であることを検証する。日付の整合は検証しない。`skipped` の支払いは、`transactionId` を持たない。
- 契約の予定の作り方が2通りある。サブスクなど（`totalPayment == nil`）は、`generatePayments` が、契約の `firstDueDate`・`interval`・`expectedAmount` から、未確定の予定を作り直す（`isOverridden` の予定を除く）。`saveContract(_:effectiveFrom:)` は、予定の日付が変わると、新しい系列を作り、`effectiveFrom` 以降の未確定の予定を取り消して作り直す。分割払いの計画（`totalPayment != nil`）は、登録時にすべての支払いを作り、再生成しない。計画の契約は、`saveContract` では、名前・メモなどの文章だけが変えられる。
- 履歴（`HistoryView`）の取引の編集は `EditTransactionView`、削除はスワイプと確認ダイアログ。管理の「支払予定」（`ScheduledPaymentsView`）の「処理済み」は、契約名・期日・状態だけを出し、操作はない。

## Goals / Non-Goals

**Goals:** 履歴では、変更できない特別な記録だけを、変更しようとする前に分かるようにし、それ以外は調整のために編集できる。管理で、契約の支払いの記録を、以後の登録に反映しながら書き換えられる。

**Non-Goals:** 分割払い・ローンの金額・内訳の書き換え（既存の「残りの条件の変更」「繰上返済」を使う）、分割払い・ローンの記録の取り消し、返金の取り消し、スキップの取り消し、さかのぼった反映。

## Decisions

### D1. 「結びついた取引」は、支払い・返金から導く（保存形式に項目を足さない）
`FinanceRules.recordLink(of: transaction, payments:, contracts:, refunds:)` を追加し、次のいずれかを返す。
- `.none`: 結びつきなし。
- `.simplePayment(payment, contract)`: サブスクなど、分割払い・ローン以外の契約の支払いに結びついている（`payment.transactionId == transaction.id`）。
- `.settlementPayment(payment, contract)`: 分割払い・ローンの支払いの利息の取引。
- `.refunded`: 返金が付いている（`refund.originalTransactionId == transaction.id`）。
画面、Domain の拒否、Store の拒否が、この1関数を使う。
- 理由: 「フラグ」に相当する情報は、すでに支払い・返金の側に保存されている。取引に別の項目を足すと、バックアップの形式と、2つの記録の食い違いが増える。
- 代替: `Transaction.source == .lifecost` を目印にする案。旧 LifeCost の取り込みなど、支払いに結びつかない `.lifecost` の取引が、誤って変更不可になるため取らない。

### D2. 履歴は、特別な記録だけグレーアウトする
- 特別な記録は、`.settlementPayment` と `.refunded`。理由は、前者が精算の記録（出金・元金の減少）と対で、後者が返金の記録と対のため、取引だけを変えると整合が壊れること。
- `EditTransactionView`: 特別な記録では、すべての入力と保存を無効（グレーアウト）にし、理由と、（`.settlementPayment` では）管理の「支払予定」へ移るボタンを出す。`.refunded` には、管理への導線はない（返金の取り消しが対象外のため）。
- `HistoryView` のスワイプ: 特別な記録では「削除」を出さない。`.settlementPayment` では「管理で変更」を出す。「返金」は従来どおり。
- それ以外（`.none`、`.simplePayment`）は、従来どおり編集できる。
- 理由: 保存や削除の確認まで進めてから拒否すると、入力が無駄になり、拒否の理由も伝わらない。

### D3. 履歴でのサブスクの記録の編集は、その記録の調整にとどめる
`.simplePayment` の取引を履歴で編集して保存すると、`FinanceUseCases.updateManual` が、取引・口座の記録・支払いの `actualAmount` を、同じ額・日付に更新する（`dueDate`・`status`・`transactionId` は変えない）。契約と以降の予定は変えない。
- 理由: 履歴は、記録の誤りの調整の場にする。以後への反映は、意図して行う操作にしたいので、管理の書き換え（D4）に分ける。
- `.simplePayment` の取引を履歴で削除すると、記録の取り消しとして扱い、確認が「未確定に戻す」「スキップにする」「キャンセル」を出す（D5）。

### D4. 管理の書き換えは、記録を直し、以後の予定に必ず反映する
管理の「支払予定」の「処理済み」の記録済みの行を選ぶと、書き換え画面（シート）を開く。保存は `FinanceUseCases.correctRecordedPayment(paymentId:date:amount:categoryId:memo:)`。1回の `apply` の中で行う。反映は、必ず行う。
- **サブスクなど（`totalPayment == nil` で、分割払い・ローン以外）**:
  1. 記録を直す（D3 と同じ。取引・口座の記録・`actualAmount`）。
  2. 契約を更新する: `expectedAmount` を訂正後の金額に、`firstDueDate` の日にちを訂正後の日にちに（月は変えず、月末を超える日は月末に丸める）。
  3. `effectiveFrom` を、訂正した支払いの次の期日として、既存の `saveContract` の経路（新しい系列を作り、以降の未確定の予定を取り消して作り直す）で、以降の予定を作り直す。訂正した記録そのものと、それ以前の支払いは変わらない。
- **分割払い・ローン（精算の記録）**:
  1. 日付を直す: 精算の口座の記録（`loanSettlement`）、利息の取引、利息の取引の口座の記録の日付を、まとめて同じ日付にする。金額と元金・利息の内訳は変えない（変更できない旨と、「残りの条件の変更」「繰上返済」の案内を、画面に表示する）。ジャンル・メモは、利息の取引について書き換えられる。
  2. 以降の未確定の予定の支払日（`dueDate`）を、訂正後の日にちに合わせる（月は変えない。月末を超える日は月末に丸める）。計画の支払いは登録時にすべて作られ、再生成されないため、保存済みの `dueDate` を直接更新する（`coverageStart` は変えない）。
- 理由: 分割払い・ローンの記録は、精算の記録と利息の取引が対で、整合のために履歴ではグレーアウトにする。管理では、専用の操作で、対のすべての記録を1つの `apply` で同じ日付にするため、整合が保たれる。金額と内訳は、元金の残りと最終回の整合（`remainingPrincipal == 0`）に波及するため、この変更では書き換えない。
- 代替: 反映を、保存のときに選ばせる案。管理者が「必ず反映」と回答した（2026-12-01）ため取らない。反映しない書き換えは、履歴での編集（D3）が受け持つ。
- 注意: 計画の契約の `dueDate` を、`FinanceRules.validate` が、契約の `firstDueDate` と `interval` から導く日付と照合していないことを、実装前に確認する（`validate` の支払いの検証は、日付の範囲だけを見る）。

### D5. 取り消しは、支払いの状態を選ぶ操作にする（サブスクなどのみ）
書き換え画面と、履歴の `.simplePayment` の削除に、「記録を取り消す」を置く。確認ダイアログが「未確定に戻す」「スキップにする」「キャンセル」を出す。`FinanceUseCases.revertRecordedPayment(paymentId:to:)`（`to` は `.pending` または `.skipped`）が、1回の `apply` の中で、取引・口座の記録を取り除き、支払いの `actualAmount` と `transactionId` を nil にして、状態を `to` にする。
- 「未確定に戻す」を選ぶと、支払予定に再び出る。その契約が自動記録（`automaticallyRecordPayment`）で、支払日が過ぎているときは、**次の起動で再び記録される**（`recordAutomaticSubscriptions`）。ダイアログに、この旨を表示する。
- 「スキップにする」は、その回を払わなかったものとして残す。再び記録する手段は、今のアプリにはない（処理済みの行に、スキップの取り消しはない）。ダイアログに、この旨を表示する。
- 理由: 取引だけを消すと、支払いが「記録済み」のまま取引を失い、`FinanceRules.validate` が壊れた状態になる。取り消しは、3つの記録を同時に戻す1つの操作にする。

### D6. Domain と Store の拒否は、防御として残し、文言を改める
`updateManual`・`Store.delete` は、特別な記録（`.settlementPayment`、`.refunded`）の編集・削除を、引き続き拒否する（画面の前段をすり抜けた場合への防御）。拒否は `FinanceError.linkedToPayment`（「この取引は分割払い・ローンの支払いの記録です。管理の『支払予定』から変更してください。」）、返金は「返金の記録があるため変更・削除できません」とし、入力ミスを示す `invalid` と区別する。`StoreError.conflict` の文言も、結びつきが原因のときは同じ趣旨にする。

### D7. 保存形式は変えない
`ScheduledPayment`・`AccountPosting`・`Transaction`・`FinanceContract` の項目は、そのまま使う。バックアップのバージョンと移行は、変更なし。

## Risks / Trade-offs

- [反映の「必ず」が、意図しない契約の変更になる] → 書き換え画面に、「以降の予定の金額と支払日も、この内容に変わります」と常に表示し、保存前に分かるようにする。さかのぼった反映はしない。
- [サブスクの反映で、`saveContract` が系列を作り直し、`isOverridden` にした以降の予定が取り消される] → 実装前に、`isOverridden` の予定の扱いを確認し、仕様に反映する（確認できるまで、実装に入らない）。
- [履歴での編集（D3）は反映しないため、同じ契約で、記録と契約の予定額が食い違う] → 履歴の編集は「その記録の調整」で、契約の予定額は、従来から実績額と別に持つ。以後への反映は、管理の書き換え（D4）で、意図して行う。
- [分割払い・ローンの日付の書き換えが、利息の取引の日付と、精算の日付の食い違いを生む] → 3つの記録を、1回の `apply` で同時に更新する。
- [「未確定に戻す」で、自動記録が復活する] → ダイアログで明示し、「スキップにする」を同時に出す（D5）。
- [スキップは取り消せない] → ダイアログで明示する。スキップの取り消しは、別の変更で検討する。
- [履歴の判定と、Domain の判定が食い違う] → 判定は `recordLink` の1関数に置き、画面・Domain・Store が呼ぶ（D1）。
