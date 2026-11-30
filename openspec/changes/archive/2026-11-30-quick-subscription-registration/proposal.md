# Proposal

## Why

サブスクの登録は、最小の入力でも項目が多い。現在のコードで確認した事実は次のとおり。

- 追加は 管理 → 契約 → 契約を追加 → サービスから選ぶ → 名前だけ反映 → 長いフォーム。契約の追加画面は種類を問わず多数の項目を持ち、最小の入力でも「周期と日付」の2つの日付（対象期間の開始、最初の支払日）が見える。
- サービス選択は名前だけを反映する（既存の要件）。選んだ後に、金額へ進む導線がない。
- 支出カテゴリの既定は、最初の有効な支出カテゴリで、毎回選び直す。

## What Changes

- サブスクの新規追加を、専用の簡易フォームにする。初期表示は、サービス・契約名、予定支払額、周期（月ごと・年ごと）、次の支払日。
- カテゴリ、支払元、金額が毎回変わる、自動確定、終了日、解約期限、更新日、メモを「詳細」に畳む。
- 省略した項目に既定値を設定する。支出カテゴリは直前に保存した契約のものを使う。
- 画面を開いたとき金額欄、サービス選択後に金額欄、手入力の選択後に名前欄へフォーカスする。
- 保険・その他の固定費・ローンの追加と、既存契約の編集は、現在の全項目の画面のままにする。

## Capabilities

### New Capabilities
- `subscription-quick-registration`: サブスクを最小項目で登録する簡易フォームと、詳細項目の段階的な開示。

### Modified Capabilities
なし（サービス選択が名前だけを反映する既存の要件は保つ）。

## Impact

- 画面: 新しい `SubscriptionQuickView`。`ContentView.swift` のルートのシート（`.subscription` の遷移先）、`FinanceContractsView.swift`（「契約を追加」）。
- Domain: `QuickSubscription.makeContract`。端末ローカルの `DevicePreferences` に、直前の契約カテゴリを追加する。
- 保存形式・JSON バックアップ・同期スキーマ: 変更なし。
- テスト: `SubscriptionServiceSelectionUITests` を簡易フォームに合わせて更新する。
- 前提: `add-ui-test-ci` と `unify-registration-entry`（`registration` の入口）がマージ済みであること。
