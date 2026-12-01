# Proposal

## Why

分割払いの登録は、入力が重く、口座がないと行き止まりになる。現在のコードで確認した事実は次のとおり。

- 入力は6セクション・10項目以上。手数料のない分割（総額＝購入額）でも、購入額と支払総額を両方入力する。
- 支払元の口座と未払口座がなければ保存できない（`InstallmentRegisterView.problem`）。口座の作成は別の管理画面で、登録の途中から作れない。
- 月々の支払額は、入力が揃った後の「支払予定」セクション（フォームの下部）でしか分からない。

## What Changes

- 「手数料・利息あり」トグル（既定オフ）。オフでは購入額だけで登録し、支払総額は購入額と同じにする。
- 購入額と回数の直下に、1回あたりと最終回の支払額の目安を、保存時と同じ計算で出す。
- 購入日、支出カテゴリ、ボーナス月、所有物、メモを「詳細」に畳む。詳細に入力エラーがあるときは、詳細を開いてエラーを出す。
- 口座が足りないとき、不足している種類を示し、名前と種類だけでその場で作れるようにする。

## Capabilities

### New Capabilities
なし

### Modified Capabilities
- `installment-payments`: 手数料なしの簡易入力、月々の支払額の目安、詳細項目の開示、登録画面内での口座の作成を追加する（既存の登録条件・端数・集計の要件は変えない）。

## Impact

- 画面: `InstallmentViews.swift`（`InstallmentRegisterView`）。新しい `QuickAccountView`。
- ドメイン・保存形式・JSON バックアップ: 変更なし。口座の保存は既存の `model.saveAccount`。
- テスト: `InstallmentScheduleTests` に手数料なしのケース。`InstallmentRegistrationUITests` を、口座なしから登録まで進むシナリオに更新する。
- 前提: `add-ui-test-ci` がマージ済みであること。`unify-registration-entry` とは独立（同じ UI テストを触るため、後からマージする側が rebase する）。
