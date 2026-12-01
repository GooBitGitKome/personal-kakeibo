# Design

## Context

動機と変更の一覧は proposal.md、要件は specs/ を参照。

- `InstallmentRegisterView` の保存条件は `problem`、プレビューは `InstallmentSchedule.make` / `BonusSchedule.make`。
- 既存の `AccountEditorView` は、開始日・開始残高・アーカイブを持つ管理用の画面で、`private`。
- Domain は `swift test` で検証できる。画面は UI テスト（シナリオ起動）で確認する。

## Goals / Non-Goals

**Goals:** 手数料なしの分割を、最小の入力で登録できる。口座がなくても、登録完了まで進める。

**Non-Goals:** 登録後の詳細・取消・繰上返済の画面、支払総額と回数の計算ルール、口座管理画面。

## Decisions

### D1. 同じ画面で入力を畳み、計算は既存の関数を使う
`InstallmentRegisterView` を作り直さず、次を変更する。
- 「手数料・利息あり」トグル（既定オフ）。オフのとき `total = principal`。
- 金額・回数の直下に、`InstallmentSchedule.make`／`BonusSchedule.make` の結果から1回あたりと最終回の額を出す。保存時と同じ関数なので、表示と保存結果は一致する。
- 購入日、カテゴリ、ボーナス月、所有物、メモを、「詳細」ボタン（開閉の状態をアクセシビリティの値で伝える）の下へ畳む。`problem` が詳細の項目によるときは、詳細を開く。`DisclosureGroup` は使わない（CI の UI テストで、開閉の操作と内容の検出が安定しなかったため）。

### D2. 登録途中の口座は、名前と種類だけの小さな画面で作る
`QuickAccountView`（名前＋種類、残高0、開始日は今日）を新設する。種類の選択は、支払元は現金・銀行口座、未払口座はクレジットカード・借入金に限る。保存は既存の `model.saveAccount` を使い、保存後にその口座を選択済みにする。
- 理由: `AccountEditorView` は管理用で項目が多く、登録の途中に開くには重い。名前と種類があれば足り、後から口座管理で編集できる。
- 代替: `AccountEditorView` を再利用する案。開始日と開始残高の入力が、登録の途中の目的に合わないため採らない。

## Risks / Trade-offs

- [「手数料・利息あり」の既定オフで、手数料つきの分割を総額の入力なしに登録してしまう] → トグルの直下に「手数料・利息がある場合はオン」と表示する。登録後の詳細画面には、手数料・利息の合計が既に表示される。
- [`InstallmentRegistrationUITests` が、`unify-registration-entry` と競合する] → 後からマージする側が rebase し、シナリオ起動の入口に合わせる。
