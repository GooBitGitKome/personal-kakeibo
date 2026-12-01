# Tasks

## 1. テスト専用の起動シナリオ

- [x] 1.1 `Infrastructure/` にシナリオ（`empty`、`accountsOnly`、`withContracts`）の初期データ作成を追加する。日付は実行日からの相対値とする。`Tests/PersistenceTests/` に、各シナリオの件数と、月末・月初の日付での結果を確認するテストを追加し、`swift test --filter PersistenceTests` が成功する
- [x] 1.2 `PersonalKakeiboApp.start()` で `-uiTestScenario` を読み、メモリ上のストアと専用の `UserDefaults` で起動する。未知の名前では起動失敗を表示する。引数なしの起動が変わらないことを、既存の `swift test` の成功と、Simulator ビルドの成功で確認する

## 2. 既存の UI テストの移行とスキーム

- [x] 2.1 `project.yml` のスキームに `PersonalKakeiboUITests` を含め、`xcodegen generate` の後に `xcodebuild test -scheme PersonalKakeibo -destination 'platform=iOS Simulator,name=iPhone 17 Pro'` でテストが実行されることを確認する
- [x] 2.2 `FreshStartNavigationUITests`、`InstallmentRegistrationUITests`、`SubscriptionServiceSelectionUITests` を、シナリオ起動へ移行する。再起動後の保持の確認は、シナリオなしで起動する `PersistentLaunchUITests` へ切り出す。`swipeUp` の繰り返しを、シナリオに合わせた直接の操作へ置き換える。移行した3クラスが、`ui-tests` と同じ `-skip-testing` 付きのコマンドで、2回続けて成功する
- [x] 2.3 ウィジェットの3クラス（`QuickExpenseUITests`、`WidgetRegistrationUITests`、`InlineWidgetDisabledButtonsUITests`）と `PersistentLaunchUITests` は、実際の共有ストアとホーム画面を使うため、起動方法を変えず、CI から除外する。除外の一覧を `Tests/UITests/README.md` に書き、`xcodebuild test -list-tests` ではなく `-skip-testing` の指定と一致していることを確認する

## 3. CI

- [x] 3.1 `ci.yml` に、別ジョブ `ui-tests` を追加する（`xcodebuild test`、`-skip-testing` で2.3の4クラスを除外、`-resultBundlePath`、`-retry-tests-on-failure`、`-test-iterations 2`、結果バンドルの `upload-artifact`）。PR で `verify` と `ui-tests` の両方が実行され、成果物がダウンロードできることを、実際の PR の実行結果で確認する
- [x] 3.2 署名なしで UI テストが動かない場合の対処を行い、`main` への push でも `ui-tests` が成功することを確認する

## 4. アクセシビリティ監査

- [x] 4.1 `Tests/UITests/` に、5つのタブそれぞれで `performAccessibilityAudit` を実行するテストを追加する。見つかった問題は、修正するか、理由つきの例外として明示し、`ui-tests` が成功する

## 5. ドキュメントと設定の手順

- [x] 5.1 `CONTRIBUTING.md` に、マージ前の実機確認の節を追加する（実機確認の範囲、`device-verified` を付けるコマンド、最新化後の再確認）。「CI の成功は UI テストの合格を意味しない」の記述を、現状に合わせて更新する。記載のコマンドが、テスト用の PR で実行できることを確認する
- [x] 5.2 `docs/validation.md` に、UI テストの実行方法と、CI で確認した範囲・未確認の範囲を記録する。`docs/device-validation.md` に、CI が除外した4クラスを実機で実行する手順を追記する。記載のコマンドが実装と一致することを確認する

## 6. 実機確認と記録

- [x] 6.1 PR のブランチを実機にインストールし、通常起動（引数なし）で、既存データを持つ端末の起動と保存が壊れていないことを確認する。CI が除外した4クラス（ウィジェット3本と `PersistentLaunchUITests`）を実機で実行して結果を PR に記録する。PR の先頭コミットに `device-verified` を付ける（この PR は、設定の有効化前なので、付けなくてもマージできる）（結果の記録: [docs/validation.md](../../../../docs/validation.md)。管理者が「実機確認完了」と報告し、4クラスとも成功と回答した。端末・OS・実行日時は未記録。「既存データを持つ端末の起動と保存」の確認は、報告に明示されていない）

## Workflow follow-up

- この変更をマージした後、管理者が `main` のブランチ保護または ruleset を設定する（design.md の D5）。設定は GitHub 上の操作で、リポジトリの変更ではない。
- 設定の確認として、`device-verified` のない PR がマージできないことを確かめる。
- レビューの後、この変更をアーカイブする。
