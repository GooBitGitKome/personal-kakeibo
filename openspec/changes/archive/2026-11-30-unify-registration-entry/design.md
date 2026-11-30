# Design

## Context

動機と変更の一覧は proposal.md、要件は specs/ を参照。

- タブは入力(0)・履歴(1)・ホーム(2)・管理(3)・設定(4)。管理は `NavigationStack(path: $model.managementPath)` で、`selectedTab` と `managementPath` を書き換えれば他のタブから開ける（リマインダーの通知遷移が実例）。
- 初回案内は `ContentView.welcomeDestination` で契約・所有物の入力をシートに出し、同時に管理タブへ切り替えている。
- Domain は SwiftPM ターゲットで、`swift test` で検証できる。画面の挙動は UI テスト（`add-ui-test-ci` のシナリオ起動）で確認する。

## Goals / Non-Goals

**Goals:** 分割払い 3→1 タップ、サブスク・所有物も同様。登録済みの分割払いを種類で探せる。

**Non-Goals:** 入力画面の中身の簡素化（`simplify-installment-registration`、`quick-subscription-registration`）、ホームのカード（`home-commitment-overview`）、タブ構成の変更。

## Decisions

### D1. 登録の入口は、ビューモデルの `registration` 状態とルートのシートに一本化する
`enum RegistrationRoute { subscription, installment, asset }` を `KakeiboViewModel.registration: RegistrationRoute?` として持ち、`ContentView` のルートで `.sheet(item:)` により表示する。「すぐ登録」、「＋」メニュー、初回案内は、`model.registration = …` を設定するだけにする。初回案内の `welcomeDestination` と、管理タブへの強制切り替えは削除する。
- 理由: 入口ごとにシートを持つと、位置を保つ要件を満たすために状態が入口の数だけ増える。ルートに置けば、どのタブからでも位置を変えずに開き、閉じると元の画面に戻る。
- この変更の時点では、`.subscription` は既存の `ContractEditorView`（種類はサブスクが初期値）、`.installment` は `InstallmentRegisterView`、`.asset` は `AssetEditorView` を開く。サブスクの遷移先は、`quick-subscription-registration` が差し替える。
- 契約一覧内の既存の「契約を追加」は、画面内のシートのまま残す。

### D2. 契約一覧は、種類の絞り込みと種類別の見出しにする
`ContractFilter { all, subscription, installmentAndLoan, insuranceAndOther }` を Domain に置く（契約の種類との対応は spec のとおり）。一覧の先頭の `Picker`（セグメント）で選び、選択値は `KakeiboViewModel.contractFilter` に持つ（`home-commitment-overview` が、遷移時に指定するため）。月額換算の合計は絞り込みの影響を受けない。
- トレードオフ: 現在の「支出カテゴリ別の小計」は一覧からなくなる。カテゴリは行の副題に出し、カテゴリ別の支出の確認はホームの「カテゴリ別支出」に任せる。

### D3. 管理メニューの名称は、spec の要件の変更として扱う
「契約・サブスクリプション・保険」は、`separate-management-settings-entry` の要件が文言まで定めている。名称変更は、その要件を MODIFIED する差分として、この変更に含める。

## Risks / Trade-offs

- [ルートのシートと、契約一覧内のシートが同時に開く] → ルートのシートは、画面内のシートが開いている間は開かない。UI テストで確認する。
- [名称変更で、既存の UI テストが失敗する] → 同じ PR で更新する。
- [未アーカイブの変更との競合] → 先にアーカイブする（proposal の前提）。
