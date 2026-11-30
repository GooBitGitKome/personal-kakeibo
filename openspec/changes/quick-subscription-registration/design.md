# Design

## Context

動機と変更の一覧は proposal.md、要件は specs/ を参照。

- `ContractEditorView` は約20の `@State` を持ち、種類によって分岐する。サービス選択 `SubscriptionServicePickerView` は `navigationDestination` で開き、名前だけを反映する。
- `unify-registration-entry` が、`KakeiboViewModel.registration` とルートのシートを導入済み。この変更は、`.subscription` の遷移先を差し替える。
- `DevicePreferences` は `UserDefaults` に端末ローカルの設定を保存する。同期対象のスキーマではない。

## Goals / Non-Goals

**Goals:** サブスクを、サービス・金額・周期・次の支払日の4項目で登録できる。

**Non-Goals:** 既存契約の編集画面の簡素化、サービス別の標準料金の同梱（料金は改定されるため、誤った金額を既定にしない）。

## Decisions

### D1. 簡易登録は、別の `SubscriptionQuickView` として作る
`ContractEditorView` に簡易モードを足さず、サブスクの新規追加専用の画面を作る。「詳細」は、開閉の状態をアクセシビリティの値で伝える明示的なボタンで開閉する（`DisclosureGroup` は、CI の UI テストで操作と内容の検出が安定しなかったため使わない。`simplify-installment-registration` と同じ）。画面の題名は、既存の UI テストと画面遷移の戻るボタンに合わせて「契約を追加」のままにする。保存は Domain の `QuickSubscription.makeContract(...)` が `FinanceContract` を組み立てる（種類=サブスク、間隔=1×周期、開始日=次の支払日、状態=利用中、固定額、支払元なし）。保存の検証は既存のユースケースを共用する。
- 理由: 既存の編集画面に簡易モードを混ぜると、既存契約の編集に回帰を起こしやすい。専用画面なら、既存の編集画面を変えずに済む。
- 代替: 既存画面でセクションを畳む案。保険・ローンの入力と条件分岐が絡み、簡易入力で「どの項目が既定値か」が読めなくなるため採らない。

### D2. 支出カテゴリの既定は、端末ローカルに保存する
直前に保存した契約のカテゴリを `DevicePreferences` に保存する。アーカイブ済み・存在しないカテゴリのときは、最初の有効な支出カテゴリを使う。
- 理由: 同期対象のスキーマを変えない。別端末では最初の有効な支出カテゴリになる。

### D3. フォーカスの制御
画面を開いたとき、金額欄にフォーカスする。サービス選択からの復帰（`choosingService` の変化）で金額欄、「その他・手入力」の選択で名前欄にフォーカスする。

### D4. 入口の差し替え
`registration == .subscription` の遷移先を `SubscriptionQuickView` にする。契約一覧の「契約を追加」は、保険・その他の固定費・ローンの追加として、種類の選択を持つ既存の `ContractEditorView` のまま残す。

## Risks / Trade-offs

- [簡易入力は開始日を次の支払日に固定する。契約の開始日が過去の場合に、使用期間への配分が実際とずれる] → 画面に「開始日は次の支払日になります。詳細で変更できます」を示し、詳細に開始日を含める。
- [`SubscriptionServiceSelectionUITests`（約290行）の更新範囲が大きい] → 簡易フォームの入口と、サービス選択後のフォーカスに合わせて更新する。
