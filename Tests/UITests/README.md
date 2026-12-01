# UI テスト

## 起動方法

| 方法 | 使うストア | 用途 |
|---|---|---|
| `-uiTestScenario <empty / accountsOnly / withContracts / withRecordedPayments>` | メモリ上のストアと専用の設定領域。起動のたびに初期状態に戻る | CI と手元で実行する通常の UI テスト |
| 引数なし（`-hasCompletedWelcome` のみ） | 実際の永続ストアと App Group | 共有ストアやホーム画面を使うテスト、再起動後の保持の確認 |

シナリオの内容は `PersonalKakeibo/Infrastructure/UITestScenario.swift` を参照します。

## CI から除外するクラス

次の4クラスは、シナリオ起動にできないため、CI で実行しません（`.github/workflows/ci.yml` の「CI で実行しない」のコメントに一覧がある）。CI の成功は、これらの合格を意味しません。実機で実行し、結果を PR に記録します（[実機確認手順](../../docs/device-validation.md)）。

| クラス | 除外する理由 |
|---|---|
| `QuickExpenseUITests` | ホーム画面のウィジェットを操作し、共有ストアを使う |
| `WidgetRegistrationUITests` | 同上 |
| `InlineWidgetDisabledButtonsUITests` | 同上 |
| `PersistentLaunchUITests` | アプリの再起動をまたいで保存内容を確認するため、永続ストアが必要 |

除外のクラスを変えるときは、この表と `ci.yml` のコメントを同時に更新します。

## CI のシャード

CI は、UI テストを4つのジョブ（`UI tests shard (…)`）に分け、並列に実行します。必須チェック「UI tests on iOS Simulator」は、全シャードの成功を確認する集約ジョブです（Linux で動きます）。クラスを足したときは、`ci.yml` の `ui-tests-shard` の `matrix` のどれかに `-only-testing:PersonalKakeiboUITests/<クラス名>` を足してください。どのシャードにも、除外の一覧にも入っていないクラスがあると、集約ジョブが `scripts/check-ui-test-classes.sh` で失敗します（実行されないテストを防ぐため）。
