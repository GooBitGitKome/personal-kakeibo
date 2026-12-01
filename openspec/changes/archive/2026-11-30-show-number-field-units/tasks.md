# Tasks

## 1. 分割払いの登録画面

- [x] 1.1 `UnitField` を追加し、購入額・支払総額・支払回数・使用予定月数・ボーナス月ごとの加算額に使う。入力欄の識別子は変えない。`InstallmentRegistrationUITests` に、初期値「12」の欄の項目名と単位（アクセシビリティの名前「支払回数（回）」）を確認するテストを追加し、`xcodebuild test` が成功する

## 2. サブスクの簡易フォーム

- [x] 2.1 `quick-subscription-registration` のマージ後、`SubscriptionQuickView` の予定支払額に `UnitField` を使う。`SubscriptionQuickUITests` に、項目名と単位を確認するテストを追加し、`xcodebuild test` が成功する

## 3. 実機確認と記録

- [x] 3.1 PR のブランチを実機にインストールし、分割払いの登録画面とサブスクの簡易フォームで、項目名と単位が常に見えることを確認する。最大の文字サイズと VoiceOver での表示・読み上げを確認する。結果を PR に記録し、先頭コミットに `device-verified` を付ける（結果の記録: [docs/validation.md](../../../../docs/validation.md)。実機は「確認完了」の報告のみで、端末・OS・確認項目は未記録）

## Workflow follow-up

- PR は `add-ui-test-ci` の設定どおり、CI と `device-verified` の成功後にマージする。
- マージ後、レビューを経てこの変更をアーカイブする。
