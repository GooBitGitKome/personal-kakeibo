# Proposal

## Why

分割払いの登録画面の実機確認で、「初期値が入っている入力欄（例: 支払回数の「12」）が、項目名も単位も出ず、何の数値か分からない」という指摘があった（Issue #32）。数値の入力欄は `TextField` の題名がプレースホルダーとしてしか出ないため、値が入ると項目名が消える。購入額・支払総額・回数・使用予定月数・ボーナスの加算額・サブスクの予定支払額が該当する。

## What Changes

- 数値の入力欄を、項目名（左）と入力・単位（右、円・回・か月）を常に表示する部品 `UnitField` にする。
- 対象は、分割払いの登録画面（購入額、支払総額、支払回数、使用予定月数、ボーナス月ごとの加算額）と、サブスクの簡易フォーム（予定支払額）。
- 入力欄の識別子（UI テスト用）、入力の検証、保存の内容は変えない。

## Capabilities

### New Capabilities
- `number-field-units`: 数値の入力欄が、値の有無にかかわらず、項目名と単位を表示し、VoiceOver が両方を読み上げる。

### Modified Capabilities
なし

## Impact

- 画面: 新しい `UnitField.swift`。`InstallmentViews.swift`、`SubscriptionQuickView.swift`（`quick-subscription-registration` のマージ後）。
- テスト: `InstallmentRegistrationUITests`、`SubscriptionQuickUITests` に、項目名と単位の確認を追加する。
- 保存形式・計算・同期: 変更なし。
- 対象外: 契約の全項目の画面（`ContractEditorView`）、所有物・修理費、予算など、ほかの数値入力欄。別の Issue で扱う。
