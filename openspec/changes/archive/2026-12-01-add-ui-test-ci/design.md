# Design

## Context

動機と変更の一覧は proposal.md、要件は specs/ を参照。

- `ci.yml` は `macos-26` の1ジョブ `verify`（名前「Package tests and Simulator build」）で、`swift test` と署名なしビルドを実行する。
- `PersistenceTests` は `PersonalKakeibo/Infrastructure` と一部の ViewModel を `sources` に含む。Infrastructure に置いたコードは `swift test` で単体テストできる。
- アプリは `SharedStore.open(isWidget:)` で永続ストアを開き、`DevicePreferences` は `UserDefaults.standard` を使う。`-hasCompletedWelcome YES` のような起動引数は、`UserDefaults` の引数ドメインとして読まれる既存の方式。
- `project.yml` には `schemes:` がなく、`PersonalKakeiboUITests` は `dependencies: [PersonalKakeibo]` を持つ UI テストターゲット。
- Apple Developer Program 未加入。TestFlight と Xcode Cloud は使えない。署名の Team ID は `Config/Signing.local.xcconfig`（Git に入れない）。

## Goals / Non-Goals

**Goals:**
- UI テストが、実行日と前回のテストに左右されない。
- UI テストの失敗が、PR で見える。結果を後から調べられる。
- 実機確認の有無を、PR の先頭コミットに紐づけて、マージの条件にする。

**Non-Goals:**
- Xcode Cloud、TestFlight の利用。
- マージキュー。1人開発で、PR は順に1本ずつマージする。
- 画像比較によるスナップショットテスト、操作数の予算。
- 実機の自動化。`device-verified` は人が付ける。
- 共有ストア（App Group）とホーム画面を使うテストのシナリオ化。ウィジェットの3クラスと、再起動後の保持を確認する `PersistentLaunchUITests` は、起動方法を変えず、CI から除外して実機で実行する。

## Decisions

### D1. シナリオ起動は、既存の起動引数の方式に載せる
`-uiTestScenario <名前>` を、`-hasCompletedWelcome` と同じく `UserDefaults` の引数ドメインから読む。`PersonalKakeiboApp.start()` が、引数があるときだけ `SharedStore.open` の代わりにメモリ上の `ModelContainer`（`isStoredInMemoryOnly: true`、`cloudKitDatabase: .none`）で `Store` を作り、シナリオのデータを入れる。`DevicePreferences` も、引数があるときは専用の `UserDefaults(suiteName:)` を空にして使う。ウィジェットの共有ストアには触れない。
- 理由: 新しい仕組みを足さず、既存の流儀に合わせる。引数がなければ、分岐に入らない。
- 代替: 環境変数、専用のビルド構成。構成を増やすほどリリース用ビルドとの差が広がるため採らない。

### D2. 日付は固定せず、相対値で作る
アプリ全体に `Date()` が散らばっているため、時計を差し替えるには大きな変更が要る。代わりに、シナリオのデータを実行日からの相対日で作る（例: 次の支払日は今日、分割払いの初回は先月）。月末でも欠けないよう、日ではなく月の加算で作る。
- トレードオフ: 月末・月初の実行で、画面の表示が変わりうる。シナリオの単体テストを、月末・月初の日付でも実行して確認する。

### D3. スキームを明示し、CI で `xcodebuild test` を実行する
`project.yml` に、`PersonalKakeibo` スキームのテスト対象に `PersonalKakeiboUITests` を含める設定を追加する。CI は、既存のジョブとは別のジョブ `ui-tests` として、`xcodebuild test`（`-destination` は iOS Simulator）、`-resultBundlePath`、`-retry-tests-on-failure`、`-test-iterations 2` を指定する。`actions/upload-artifact` で結果バンドルを `if: always()` で保存する。ジョブ名は、既存の `verify` と重複しない一意の名前にする。
- 理由: 必須チェックの名前は、ワークフロー全体で一意でなければならない（GitHub の注意）。UI テストは時間がかかるため、既存のジョブと分け、失敗の切り分けを容易にする。
- 除外するテスト: ウィジェットの3クラスは、ホーム画面を操作し、ウィジェットが共有ストアへ書いた内容をアプリで確認する。再起動後の保持の確認は、メモリ上のストアでは成立しない。これらは `-skip-testing:PersonalKakeiboUITests/<クラス名>` で除外し、実機で実行する。
- 確認済み（PR #24 の CI）: 署名なし（`CODE_SIGNING_ALLOWED=NO`）でも、UI テストのランナーは Simulator で起動して実行できた。ad-hoc 署名は不要だった。

### D4. アクセシビリティ監査は、タブごとに1テスト
`XCUIApplication.performAccessibilityAudit(for:_:)` を、各タブを開いた直後に実行する。既知の問題は、例外としてテストコードに理由つきで書く（黙って許容しない）。

### D5. 実機確認は、コミットステータスで強制する
`main` のブランチ保護（または ruleset）で、次を設定する。
- プルリクエストを必須にする。
- 必須ステータスチェック: CI のジョブ（`verify`、`ui-tests`）と `device-verified`。
- 「Require branches to be up to date before merging」（strict）。
- 「Require linear history」。マージ方法は squash。
- 管理者にも適用する（「Do not allow bypassing the above settings」）。

`device-verified` は、`gh api repos/<owner>/<repo>/statuses/<sha> -f state=success -f context=device-verified` で、PR の先頭コミットの SHA に付ける。ステータスは SHA に紐づくので、コミットを積むと自動で無効になる。
- 代替: PR テンプレートのチェックボックス。仕組みで強制できないため、必須にしないことになる。
- 設定は GitHub 上の管理者操作で、私の環境（`gh` 未認証）からは行えない。手順を `CONTRIBUTING.md` に書き、管理者が設定する。

## Risks / Trade-offs

- [Simulator の UI テストの不安定さ] → 再試行は最大2回に制限する。再試行が頻発するテストは、待機条件を直す。再試行は失敗の隠蔽に使わない。
- [署名なしで UI テストが動かない] → PR #24 の CI で、動くことを確認した。残る課題は、アクセシビリティ監査の指摘（#25 の台帳）と、`Audit failed to complete in time` のような一時的な失敗で、再試行で吸収している。
- [実機確認のたびに、最新化と再確認が必要] → PR は1本ずつ順にマージする。確認済みの PR のあとに他の PR を先にマージしない。
- [`device-verified` を自分で付けられるので、強制は自己規律に依存する] → 管理者にも適用する設定にし、付ける前に PR の確認欄を埋める。1人開発では、これ以上の強制はできない。
- [必須チェックの設定時期] → この変更の PR 自身は、`device-verified` なしでマージする。マージ後に、管理者が設定を有効にする。

## Migration Plan

1. この変更の PR をマージする（`ui-tests` は必須にしない）。
2. CI の `ui-tests` が `main` で安定して成功することを、数回の実行で確認する。
3. 管理者が、ブランチ保護または ruleset を設定し、`verify`、`ui-tests`、`device-verified` を必須にする。
4. 以降の PR は、この流れに従う。ロールバックは、設定の無効化と `ci.yml` の差し戻し。
