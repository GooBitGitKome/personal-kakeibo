# Proposal

## Why

UX の変更を、画面を見ずにマージしないための土台がない。現在のコードで確認した事実は次のとおり。

- `ci.yml` は `macos-26` で `swift test` と署名なしの Simulator ビルドだけを実行し、UI テストを実行しない。`project.yml` に `schemes:` がなく、自動生成されるスキームが UI テストを含むかは未確認。
- UI テスト6本は `-hasCompletedWelcome` だけを渡し、永続ストアで起動する。テスト間で状態が漏れる。`InstallmentRegistrationUITests` は `swipeUp` を最大12回繰り返してメニューを探す。
- 実機での確認は人が行うが、確認したことを GitHub 上で確認する仕組みがない。確認前のコミットや、確認後に積まれたコミットがマージされうる。
- Apple Developer Program には加入していない。TestFlight と Xcode Cloud は使えない。実機確認は、Xcode から実機へ直接インストールして行う。

## What Changes

- テスト専用の起動シナリオ `-uiTestScenario <名前>` を追加する。メモリ上のストアと、初期データのシナリオ（空、口座のみ、契約あり）で起動する。引数がなければ従来どおりに動く。既存の `-hasCompletedWelcome` と同じ起動引数の方式。
- 既存の UI テストのうち、アプリだけで完結する3クラス（`FreshStart`、`InstallmentRegistration`、`SubscriptionServiceSelection`）を、シナリオ起動へ移行する。再起動後の保持の確認は `PersistentLaunchUITests` に切り出す。ウィジェットの3クラスと合わせて、共有ストアを使う4クラスは CI から除外し、実機で実行する。
- UI テストを実行するスキームを明示し、CI（`pull_request` と `main` への push）で `xcodebuild test` を実行する。結果バンドルを成果物として保存し、失敗時は `-retry-tests-on-failure` で再試行する。
- 主要画面に `performAccessibilityAudit` を実行する UI テストを追加する。
- `main` のブランチ保護に、プルリクエスト必須、CI の必須チェック、最新化必須（strict）、直線履歴、`device-verified` のコミットステータスを設定する。`device-verified` は、人が実機確認後に PR の先頭コミットへ付ける。付け方を `CONTRIBUTING.md` に書く。

## Capabilities

### New Capabilities
- `ui-test-automation`: テスト専用の起動シナリオと、CI での UI テスト・アクセシビリティ監査の実行、結果の保存。

### Modified Capabilities
- `repository-release-workflow`: 自動チェックに UI テストを含める。マージ前の実機確認を、先頭コミットに紐づく必須ステータスとして要求する。

## Impact

- アプリ: `PersonalKakeiboApp.swift`、`Infrastructure/`（シナリオのデータ作成）。引数がない通常起動の挙動は変えない。
- テスト: `Tests/UITests/` の3クラスの移行、`PersistentLaunchUITests` の追加、アクセシビリティ監査の追加。`Tests/PersistenceTests/` にシナリオのデータの単体テスト。
- ビルド設定: `project.yml`（スキーム）、`.github/workflows/ci.yml`。
- 文書: `CONTRIBUTING.md`（実機確認とマージ、CI の説明の更新）、`docs/validation.md`。
- リポジトリ設定（管理者が GitHub 上で行う）: ブランチ保護または ruleset。
- 対象外: Xcode Cloud、TestFlight、マージキュー、画像比較のスナップショットテスト、操作数の予算。
