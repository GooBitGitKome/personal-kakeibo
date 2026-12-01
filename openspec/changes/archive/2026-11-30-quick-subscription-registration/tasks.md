# Tasks

## 1. Domain と設定

- [x] 1.1 `QuickSubscription.makeContract` を追加し、種類=サブスク、間隔=1×周期、開始日=次の支払日、状態=利用中、固定額、支払元なしの契約を組み立てる。金額0・負数の拒否と、カテゴリの既定のテストを `Tests/PersonalKakeiboDomainTests/` に追加し、`swift test --filter PersonalKakeiboDomainTests` が成功する
- [x] 1.2 直前に保存した契約のカテゴリを `DevicePreferences` に保存し、既定として使う。`Tests/PersistenceTests/` に、保存・復元、アーカイブ済みカテゴリの除外のテストを追加し、`swift test --filter PersistenceTests` が成功する

## 2. 簡易フォーム

- [x] 2.1 `SubscriptionQuickView`（名前、金額、周期、次の支払日、「詳細」）を作り、`QuickSubscription.makeContract` で保存する。金額欄、サービス選択後、手入力選択後のフォーカスを実装する。UI テストで、4項目だけの保存、金額未入力の拒否、詳細での解約期限の保存を確認し、`xcodebuild test` が成功する
- [x] 2.2 `registration == .subscription` の遷移先を差し替え、契約一覧の「契約を追加」を、保険・その他の固定費・ローンの全項目画面として残す。`SubscriptionServiceSelectionUITests` を更新し、既存契約の編集が全項目のままであることを含めて、`xcodebuild test` が成功する

## 3. 実機確認と記録

- [x] 3.1 PR のブランチを実機にインストールし、「すぐ登録」・「＋」・初回案内からの4項目だけの保存、サービス選択後に数字キーボードが出て金額へ進めること、直前のカテゴリの引き継ぎ、再起動後の保持、既存契約の編集を確認する。最大の文字サイズと VoiceOver での操作を確認する。結果を PR に記録し、先頭コミットに `device-verified` を付ける（結果の記録: [docs/validation.md](../../../../docs/validation.md)。実機は「確認完了」の報告のみで、端末・OS・確認項目は未記録）

## Workflow follow-up

- PR は `add-ui-test-ci` の設定どおり、CI と `device-verified` の成功後にマージする。
- マージ後、レビューを経てこの変更をアーカイブする。
