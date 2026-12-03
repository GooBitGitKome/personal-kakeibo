# 検証記録

## 最大の文字サイズでの表示（#25、2026-12-03）

- 管理者の Mac の Simulator（iPhone 18 Pro、iOS 27.2）で、文字サイズを AccessibilityXXXL にした画面を、入力・ホーム・管理・設定の各タブで撮影した（一時的な UI テスト。リポジトリには残していない）。
- 文字はどの画面でも大きくなり、欠けや重なりはなかった。Dynamic Type に未対応の文字はなかった。
- 読みにくかった箇所: ホームのカードの行と合計（項目名と金額が左右の狭い列に分かれ、項目名が1〜2文字ごと、金額が数字の途中「10,00 / 0円」で折り返す）、入力タブのジャンルのボタン（3列のため「日用品」が2行になり、2行目が保存のバーに隠れる）。アクセシビリティの文字サイズのときだけ、金額を項目名の下に置き、ジャンルを2列にした。撮り直した画面で、金額が1行、ジャンル名が全部見えることを確認した。
- アクセシビリティ監査（通常の文字サイズで実行）の Dynamic Type の指摘は、15件から6件に減った。消えたのは、ホームのカードの行と合計（8件）と、入力の「その他」。残ったのは、ホームの「予算の○%」と注記、設定の予算の4行で、最大の文字サイズの画面では、どれも折り返して全文が読める。監査は、折り返す通常の `Text` も指摘するため、理由をつけて例外に残した。管理の「予定と通知」の指摘は、今回の実行では出なかったが、今回の変更と関係ないため、例外の台帳に残した（画面では読める）。
- 監査の台帳から、今回の変更で消えた9件を外した。全タブの監査は、新しい指摘なしで成功した。
- 残った課題（[#53](https://github.com/GooBitGitKome/personal-kakeibo/issues/53)）: 入力タブの日付と支払元の行も、左右の狭い列に分かれて読みにくい（欠けはなく、監査も指摘していない）。
- 実機の最大の文字サイズ・コントラストを上げる設定での確認は、未実施。

## 支払いの記録の訂正・履歴の契約の支払い・分割払いのカテゴリと所有物（#40・#41・#43・#48・#49、PR #45〜#47、2026-12-02）

- `swift test`: 管理者の Mac（macOS 27.2.1、Xcode 27.2）で全件成功。新しいテスト（`RecordLinkTests`、`RecordedPaymentTests`、`PaymentRevertTests`、`HistoryPaymentsTests`、`AssetCostEstimateTests`）を含む。CI の `verify` も3本とも成功。
- UI テスト: Mac の Simulator（iOS 27.2、iPhone 18 Pro）で、`RecordedPaymentUITests`（8本）、`HistoryPaymentsUITests`（5本）、`InstallmentRegistrationUITests`（8本）、`SubscriptionServiceSelectionUITests`（5本）、履歴タブのアクセシビリティ監査が成功した。CI も最終的に成功した。
- UI テストの直した誤り（アプリの不具合ではない）: 画面外（遅延描画の下側）の要素を読んでいた、タブバーの下に半分隠れた行をスワイプしていた、スイッチのタップが効かない環境があった、取り消し後に同名の「支払予定」の行を取引の行と取り違えた。スワイプの原因は、Simulator の画面の階層の出力で特定した。
- `main` の取り込み（squash で統合したため、合流点が古い `main` になった）で、自動の取り込みが `FinanceHubView.swift` の処理済みの行を重複させた（PR #47）。削除し、実機で確認した版とファイルが同一であることを確かめてからマージした。
- 小さい画面: iPhone 17e の Simulator で、分割払いの登録画面の既存の UI テスト2本（`testCancellingAccountCreationCreatesNothing`、`testRegistrationIsBlockedUntilAccountsExist`）が、フォームの下端に届かず失敗した。iPhone 18 Pro と CI では成功。原因は未特定（#43 で上部に行を足したことが関わる可能性）。
- CI の環境: GitHub の macOS ランナー（`macos-26`）が割り当てられず、1つのシャードが約4時間（4回）キャンセルされた（「The job was not acquired by Runner of type hosted even after multiple attempts」。GitHub の状態ページは正常）。公開リポジトリのため、Actions の分の上限は原因ではない。
- 実機: 管理者が「#45 #46 #47 実機確認完了」と報告した（2026-12-01）。端末・OS・確認した項目（`docs/device-validation.md` の #40 の手順 1〜8、#41 の 1〜6、#43 の 1〜6）、最大の文字サイズと VoiceOver の結果は、報告に含まれておらず**未記録**。
- 直していない既存の問題（#49 の調査で判明）: 変更した日より前に確認していない予定が残っている状態で、契約の支払日などを変えると、保存が「金額、日付…を確認してください」で拒否される。
- すでに同じ月に二重の記録がある既存のデータは、移行では直さない。取り消しの「スキップにする」で消す。

## CI が除外した4クラスの実機での実行（add-ui-test-ci のタスク 6.1、2026-12-01）

- 管理者が「実機確認完了」と報告し、確認の対象が 6.1（CI が除外した4クラスの実機での実行）であること、4クラス（`QuickExpenseUITests`、`WidgetRegistrationUITests`、`InlineWidgetDisabledButtonsUITests`、`PersistentLaunchUITests`）とも成功したことを、質問への回答で答えた。
- 端末・OS のバージョン、実行日時、テストの件数と所要時間は、報告に含まれておらず**未記録**。実行のログや結果は、リポジトリにない。
- 6.1 には、「通常起動（引数なし）で、既存データを持つ端末の起動と保存が壊れていないこと」の確認も含まれる。報告に明示されておらず、**確認したかどうかは不明**。
- これで `add-ui-test-ci` の全タスクが完了し、アーカイブした。

## CI の UI テストの並列分割（#35、PR #36、2026-11-30）

- 背景: `ui-tests` は1ジョブで通常約23分、遅い環境では約52分かかった。同日、PR #34 の CI が、runner に割り当てられずにキャンセル（2回）、アクセシビリティ監査の時間切れ（1回）、再度キャンセル（1回）と続き、5回目の試行で成功した。
- 実装: UI テストを4つの macOS ジョブ（シャード）に分け、必須チェック「UI tests on iOS Simulator」を、全シャードの成功を確認する Linux の集約ジョブにした。`scripts/check-ui-test-classes.sh` が、どのシャードにも「CI で実行しない」一覧にも入っていないクラスを検出する。
- CI（実行 46530387163、2回目の試行）: 4シャード、`verify`、集約ジョブが成功した。`quick-subscription-and-home` は、1回目に runner に割り当てられずキャンセルされ、そのシャードだけを再実行した。
- 確認できたこと: シャードがキャンセルされると集約ジョブが失敗する（2回）。`HomeCommitmentUITests` を足す前の `main` で、検査が「どのシャードにも入っていない」と失敗した。
- **実行時間の短縮は確認できなかった**: 最も遅いシャードが約20分（`service-selection`、`quick-subscription-and-home`）。ランナーが遅い時間帯で、分割前の通常（約23分）と大きくは変わらない。効果として確認できたのは、環境の理由で失敗したときに、失敗したシャードだけを再実行できること。混雑していない時間帯の実行は、未確認。
- 未確認: テストの失敗（キャンセルではなく）で集約ジョブが失敗すること。
- `device-verified`: アプリの動作を変えない PR のため、管理者の許可を得て、説明を「実機確認の対象なし（CI の構成のみ）」として付けた。

## 数値の入力欄の項目名と単位（#32、PR #33、2026-11-30）

- CI（実行 46408984081）: `verify` と `ui-tests` の両方が成功した。`InstallmentRegistrationUITests` と `SubscriptionQuickUITests` に、項目名と単位（アクセシビリティの名前「支払回数（回）」など）を確認するテストを足した。
- 修正した不具合: `UnitField` の入力欄を削除する UI テストが、右寄せの欄の右端をタップせずに失敗した（右端をタップしてから削除するよう修正）。サブスクの簡易フォームで、サービス選択後に、金額欄にフォーカスが移らない問題があり、初回フォーカスの制御を直した。
- 実機: 管理者が「実機確認完了。単位表示も分かりやすくなった」と報告した（2026-11-30）。端末・OS・確認した項目・最大の文字サイズと VoiceOver の結果は、報告に含まれておらず**未記録**。簡易フォームのフォーカス（サービス選択後は金額、手入力は名前）と、右寄せの欄のカーソル位置は、報告にあるかどうか**不明**。

## ホームの予算と固定的な支払いのカード（#23、PR #34、2026-11-30）

- CI（実行 46506499398、5回目の試行で成功）: `verify` と `ui-tests` の両方が成功した。`swift test` は 152 件成功、失敗 0（`CommitmentOverviewTests` を含む）。`HomeCommitmentUITests` の5本（予算あり、実質家計簿でも残る、予算なしと設定、空欄の拒否、行からの絞り込み）が成功した。
- 試行の経過: 1〜2回目は runner に割り当てられずキャンセル、3回目は `ui-tests` が約52分かかりアクセシビリティ監査の4タブが「Audit failed to complete in time」で時間切れ、4回目はキャンセル。コードは変えていない。
- **「予算を超えています」の表示は、UI テストがない**（Domain の `exceedsBudget` のテストのみ）。実機の確認が唯一の確認だが、報告に含まれているかは**不明**。
- PR #33 のマージ後、競合したため、`main` の上にコミットを載せ直した。コードとテストの9ファイルが、載せ直す前と同一であることを確認した。
- 実機: 管理者が「#33 #34 ともに実機確認完了」と報告した（2026-11-30）。端末・OS・確認した項目・最大の文字サイズと VoiceOver の結果は、報告に含まれておらず**未記録**。
- アクセシビリティの台帳は、ホームの指摘が加わり約50件になった。Dynamic Type の指摘が、カード以外の通常の `Text` にも出ている。[#25](https://github.com/GooBitGitKome/personal-kakeibo/issues/25) で、原因を切り分ける。

## サブスクの簡易登録（#22、PR #31）と分割払いの簡易登録（#21、PR #29）（2026-11-30）

- 各 PR の CI（`verify`、`ui-tests`）は成功してマージした。実行番号と件数は、この記録に残していない（PR のチェックを参照）。
- #21: 手数料のトグル（既定はオフ）、1回あたりの目安、詳細の畳み込み、口座のその場作成（`QuickAccountView`）。詳細の開閉は、`DisclosureGroup` が XCUITest で不安定だったため、明示的なボタンにした。
- #22: `SubscriptionQuickView`（名前・金額・周期・次の支払日）、直前のカテゴリの引き継ぎ（`DevicePreferences`）。
- 実機: 管理者が「Okay」と答え、#29 と #31 を、#31 の実機確認でまとめて確認したものとして扱った（2026-11-30）。端末・OS・確認した項目は**未記録**。#29 は、単独の確認の報告がなかった。
- CI で再現した不安定なテスト（原因は未特定、再実行で成功）: `SubscriptionServiceSelectionUITests` の C が入力した「Spotify 家族」の最後の1文字を落とす、B で `contract.paymentAccount` が hittable でない。

## 登録の入口の統一（#20、PR #28、2026-11-30）

- CI（実行 46324519267）: `verify` と `ui-tests` の両方が成功。`swift test` は 134 件成功、失敗 0（`ContractFilterTests` 3 件を含む）。`RegistrationEntryUITests` の6本（すぐ登録の3画面、ホームと管理の「＋」、保存後にホームへ戻る、初回案内の分割払い、絞り込みと分割払いの行）が成功した。
- 最初の実行は、`ContentView.swift` の式が型検査の時間制限を超えて失敗した（式を分割して修正）。続く実行では、管理タブの監査に5件の指摘が増え（台帳に追加、[#25](https://github.com/GooBitGitKome/personal-kakeibo/issues/25)）、絞り込みのテストが、遅延描画で画面外の行を探していた（絞り込み後に探すよう修正）。
- 実機: リポジトリの管理者が「確認完了」と報告した（2026-11-30）。端末・OS・確認した項目・最大の文字サイズと VoiceOver の結果は、報告に含まれておらず**未記録**。`device-verified` は、この報告を受けて先頭コミットに付けた。
- 契約一覧の「支出カテゴリ別の小計」は、なくなった（設計上のトレードオフ）。

## `main` の保護（2026-11-29）

- `main` への push の CI（実行 46319627285）で、`verify` と `ui-tests` が成功した（`add-ui-test-ci` のタスク 3.2）。
- 管理者の権限で、ruleset `main protection`（id 28357613）を作成した。PR 必須（承認 0 件）、必須チェック（`Package tests and Simulator build`、`UI tests on iOS Simulator`、`device-verified`）、最新化必須、直線履歴（squash のみ）、強制 push と削除の禁止。バイパスなし。
- PR #28 は、`device-verified` を付けるまでマージ不可（`blocked`）で、付けた後にマージできた。`device-verified` を付けずにマージできないことの確認は、ドラフトの状態の PR でのみ行った。
- 課題: 文書のみの PR にも `device-verified` が必須になる。実機で確認するものがない PR には、説明を「実機確認の対象なし」として人が付ける運用を提案中（未決）。

## UI テストの CI 実行（add-ui-test-ci、PR #24）

実装した内容: 起動引数 `-uiTestScenario`（`empty`、`accountsOnly`、`withContracts`）、`FreshStart`・`InstallmentRegistration`・`SubscriptionServiceSelection` のシナリオ起動への移行、`PersistentLaunchUITests`（再起動後の保持、シナリオなし）、5タブのアクセシビリティ監査、`PersonalKakeibo` スキームへの UI テストの追加、`ci.yml` の `ui-tests` ジョブ。

- 再起動後の保持の確認は、`FreshStart` の `testZSavedEditorsHomeAndRestart` と `SubscriptionServiceSelection` の B・C にあった。シナリオ（メモリ上のストア）は再起動で初期状態に戻るため、`PersistentLaunchUITests` の2テストへ移した。B・C の再起動の確認（Netflix、Spotify 家族用の保持）は、「カタログから選んだ契約が再起動後に残る」確認の1テストにまとめた。
- CI から除外する4クラスは [Tests/UITests/README.md](../Tests/UITests/README.md) に一覧がある。除外したクラスの合格は、CI では確認していない。
- **CI の実行結果（PR #24）**: 5回の実行で、`ui-tests` の失敗を順に解消した。
  1. 実行 46267382408: `ui-tests` 失敗。**署名なし（`CODE_SIGNING_ALLOWED=NO`）でも、UI テストは Simulator で起動して実行できた**。除外した4クラスは実行されなかった。`InstallmentRegistrationUITests` は、`installment.problem` がフォーム下部の画面外にあり、存在確認に失敗した。監査の4タブはコントラストの指摘で失敗した。
  2. 実行 46269240324: 名前の入力欄が、スクロールで画面外に出て、`InstallmentRegistration` が失敗した。監査は、最初の指摘で止まっていたため、全件を出すよう `continueAfterFailure` を変えた。
  3. 実行 46271391206: `InstallmentRegistration` が成功。監査の全指摘が出た（重複を除き 25 件。コントラスト不足 9 件、ほぼ合格 10 件、Dynamic Type の部分的な未対応 6 件）。
  4. 実行 46273697432: 既知の指摘を台帳（[#25](https://github.com/GooBitGitKome/personal-kakeibo/issues/25)）にして照合した。一部の指摘が `issue.element == nil` で届き、ラベルで照合できず、ホーム・管理・設定の3タブが失敗した。
  5. 実行 46276044740: 要素が `nil` の指摘を、台帳の件数で照合するよう変更した。**`verify` と `ui-tests` の両方が成功**。`swift test` は 131 件成功、失敗 0。
- 5回目の `ui-tests`: 14 件の実行のうち 1 件が失敗して再試行された。`testEntryTab` が `Audit failed to complete in time`（監査の時間切れ、143 秒）で失敗し、再試行で成功した。指摘の判定による失敗ではなく、環境の一時的な失敗だった。
- 移行した3クラス（`FreshStart` 2 件、`InstallmentRegistration`、`SubscriptionServiceSelection` 5 件）は、実行 4 と 5 の2回続けて成功した。
- 監査の台帳（25 件）は、指摘の原因を切り分けておらず、理由は「標準の見出し」「バーに重なる位置」などの仮説で、**未検証**。#25 で、修正するか理由を確認する。台帳にない指摘や、台帳を超える数の指摘は失敗する。
- 未実施: 除外した4クラス（ウィジェット3本と `PersistentLaunchUITests`）の実機での実行、シナリオの画面の目視、実機での確認、`main` への push での `ui-tests` の成功、`device-verified` のブランチ保護の設定と確認。

## リリース v0.2.0・v0.3.0 のタグ（2026-11-28）

利用者（リポジトリの管理者）が、2026-11-28 に、次のコミットへのタグ付けを承認した。実機・署名付きビルドの確認は、承認の時点で未実施で、タグは検証した範囲だけを示す基準点である。

| タグ | 指すコミット | CI の結果 | 内容 |
|---|---|---|---|
| `v0.2.0` | `2e64adb`（PR #14 のマージ） | `main` の実行 46139826915 が成功。`swift test` 95 件、署名なしビルド | 分割払い、Team ID の分離 |
| `v0.3.0` | リリース PR #17 のマージコミット | PR の実行と、`main` の実行が成功（結果は PR #17 に記録） | ボーナス払い |

- `v0.2.0` のコミットの `CHANGELOG.md` は、変更を [Unreleased] に書いている。リリースの節は、`v0.3.0` と同じ PR で追記した（`v0.1.0` の節の書き方と同様に、タグが指すコミットを節の冒頭に書いた）。
- 未実施（両タグ共通）: 実機・Simulator での画面の確認、署名付きビルド（#11 の受け入れ条件）、UI テストの実行（#9）、iCloud・CloudKit、VoiceOver。実施したら、結果をこの記録に追記する。
- Issue #5・#6・#11 は、実機の確認までは閉じない。受け入れ条件のうち、確認できたものだけをチェックした。

## ボーナス払い（#6）の検証（2026-11-28）

ブランチ `feature/6-bonus-payments`（`d259662`）で、`macos-26` ランナーの CI を実行した。[実行 46141991569](https://github.com/GooBitGitKome/personal-kakeibo/actions/runs/46141991569) は成功した。

- `swift test`: **125 件成功、失敗 0**（分割払いまでの 95 件と、新規 30 件）。新規の内訳は、支払予定の計算（不揃いな金額の分割、ボーナス月の金額）9 件、モデルと検証 7 件、バックアップ v6 と旧ストア 4 件、ユースケース 10 件。性質（合計の一致、利息は支払額以下）は、不揃いな金額の小さい全入力と、回数 1〜14・ボーナス月の組み合わせ 4 通り・加算額 3 通りの範囲で確認した。
- `xcodegen generate` と、署名なしの iOS Simulator ビルド: **BUILD SUCCEEDED**。
- 既存の分割払いの試験は、変更なしで成功した（`InstallmentBackupTests` の、バックアップのバージョンの期待値を 5 から 6 に更新した）。
- 仕様の各要件（登録、検査、金額、記帳と集計、取消・繰上返済、条件変更の拒否、既存の分割払いとの関係、互換性）は、ドメインとユースケースの試験で確認した。
- 未検証: Simulator・実機での画面の動作と見た目（ボーナス月のトグル、予定の表示、詳細、VoiceOver）、UI テスト（ボーナス払いの UI テストは未作成）、署名付きビルド、iCloud・CloudKit。`project.pbxproj` の `BonusSchedule.swift` の登録は手編集で、CI の再生成結果との一致は未確認。
- 既知の制限: ボーナス一括払い（1 回払い）、月ごとに違う加算額、割合での入力、ボーナス払いの条件変更は対象外。

## 分割払い（#5）の検証（2026-11-28）

ブランチ `feature/5-installment-payments`（`7fc75ab`）で、`macos-26` ランナーの CI を実行した。[実行 46133806974](https://github.com/GooBitGitKome/personal-kakeibo/actions/runs/46133806974) は成功した。

- `swift test`: **95 件成功、失敗 0**（既存 63 件と新規 32 件）。新規の内訳は、支払予定の計算 7 件（端数の性質を、回数 1〜14・総額 60 円以下のすべての入力と、Int64 の上限までの境界値で確認）、モデルと検証 9 件、バックアップ v5 と旧ストア 4 件、ユースケース 12 件。
- `xcodegen generate` と、署名なしの iOS Simulator ビルド: **BUILD SUCCEEDED**。画面の新規ファイル `InstallmentViews.swift` を含む。
- 初回のビルドは、Xcode 26.6 の型チェックのタイムアウト（`InstallmentViews.swift`）で失敗し、文字列の連結を補間に直して解消した。
- 仕様の各要件（登録、端数、記帳と集計、確認時の内訳、残額、取消、繰上返済、条件変更、互換性）は、ドメインとユースケースの試験で確認した。
- 未検証: Simulator・実機での画面の動作と見た目（登録画面、詳細、確認ダイアログ、VoiceOver）、UI テスト（追加した 1 件は未実行で、CI は `UITests` をビルドしない）、署名付きビルド、iCloud・CloudKit。コミット済みの `project.pbxproj` は、この環境に XcodeGen がないため新規ファイルを手で登録した。CI が再生成した結果との一致は未確認。
- 既知の制限: 一部の繰上返済、年率からの計算は対象外。分割払いの予定は、スキップと個別の金額編集ができない。

## 新リポジトリでの CI と Team ID の分離（2026-11-28）

履歴を作り直した新リポジトリ（[ADR 0004](decisions/0004-team-id-and-published-history.md)）で、`macos-26` ランナーの `.github/workflows/ci.yml` を実行した。

- PR #12（Team ID の分離。`6d50dc6`）: [実行 46107234376](https://github.com/GooBitGitKome/personal-kakeibo/actions/runs/46107234376) は、`swift test`、`xcodegen generate`、署名なしの iOS Simulator ビルドのすべてが**成功**した。ビルドは Team ID なしで通る。
- マージ後の `main`（`ee7036b`）: [実行 46107519900](https://github.com/GooBitGitKome/personal-kakeibo/actions/runs/46107519900) も、すべて**成功**した。
- 注: `Config/Signing.xcconfig` の `#include?` は、`Signing.local.xcconfig` がなくても動く。`xcodegen generate` で再生成した `project.pbxproj` は、CI 上でビルドできた。再生成結果と、コミット済みの手編集の `project.pbxproj` との一致は未確認。
- 未検証: `Signing.local.xcconfig` に Team ID を書いた署名付きビルド（#11 の受け入れ条件）。

## GitHub Actions での検証（2026-11-27）

環境: `macos-26` ランナー（macOS 26.7.2、Xcode 26.6 (17F113)、Apple Swift 6.3.3、iOS SDK 26.5）。ワークフローは `.github/workflows/ci.yml`（`swift test` と、署名なしの iOS Simulator ビルド）。

- `main`（`fd0b7e5`、v0.1.0 の `5dfca63` と同じソース）: 旧リポジトリの実行 45965661863 は**失敗**。`swift test` は 63 件成功（失敗 0）。署名なしビルドは `ContentView.swift:500:21` の `error: the compiler is unable to type-check this expression in reasonable time` で失敗した。ローカルの Xcode 27.2（Swift 6.4.2）では同じ式をコンパイルできた。
- 修正: 式を 3 つの `let` に分けた（[#1](https://github.com/GooBitGitKome/personal-kakeibo/issues/1)、旧 PR #2 は [#2](https://github.com/GooBitGitKome/personal-kakeibo/issues/2) に記録、表示内容は変更なし）。旧 PR の実行 45966996873 は `swift test` と署名なしビルドの両方が**成功**した（約 4 分）。
- マージ後の `main`（`ffc5965`、旧 PR #2 のマージコミット）: 旧リポジトリの実行 46101916085 は `swift test` と署名なしビルドの両方が**成功**した。失敗した実行（45965661863）は成功扱いにならず、ワークフローの権限は `contents: read` のみで、署名資格情報・タグ作成・配布の手順は含まない。
- 影響: タグ `v0.1.0`（`5dfca63`）のコミットは Xcode 26.6 ではビルドできない。公開済みのタグは動かさない。修正は旧 PR #2 のコミットで、次のタグの扱いは管理者が決める。
- 注: 上の実行 ID と SHA の一部は、リポジトリを作り直す前のものです。旧リポジトリは削除したため、実行の記録へのリンクはありません。SHA は、現在の履歴の同じ変更に読み替えています。
- CI の対象外（未実施）: UI テスト、実機・iCloud・CloudKit・VoiceOver、署名付きビルド。CI の成功は、これらの検証済みを意味しない。

## v0.1.0 基準点の検証（2026-11-27）

検証したコミット: 履歴を作り直す前の `f156ba0`（新規クローン `/tmp/kakeibo-verify` を detached HEAD でチェックアウト）。同じ内容は、現在の履歴では `5dfca63`（タグ `v0.1.0`）にあたる。`f156ba0` と `5dfca63` のソース・設定は同一で、差分は `docs/validation.md` と `CHANGELOG.md` の文面だけ。

- 環境: macOS 27.2.1 (26B131)、Xcode 27.2 (27B52)、Apple Swift 6.4.2、arm64。README が想定する Xcode 26.3 / Swift 6.2.4 とは異なる。
- `swift test --scratch-path /tmp/personal-kakeibo-build --disable-sandbox`: **成功。63 件、失敗 0**（PersonalKakeiboDomainTests 15 件、PersistenceTests 48 件、10,000 件のバックアップ試験を含む）。Swift Testing は 0 件。クローン内の `PrivacyInfo.xcprivacy` は 2 件（アプリ、Widget）。
- `xcodegen generate`: 実行後の `git status --short` は空で、追跡済みの `project.pbxproj` は `project.yml` から再生成した内容と一致する。
- `xcodebuild build -project PersonalKakeibo.xcodeproj -scheme PersonalKakeibo -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO`: **BUILD SUCCEEDED**（新しい DerivedData）。
- 経緯: 先に Git 管理外の `.rollback/` を持つ作業ツリー（HEAD `04822fd`）で `swift test` を実行すると、`multiple resources named 'PrivacyInfo.xcprivacy' in target 'PersistenceTests'` で失敗した。`PersistenceTests` は `path: "."` で、SwiftPM は Git の無視設定に関係なくリポジトリ全体を走査するため、`.rollback/` 内のコピー 4 件も検出された。`Package.swift` にアプリと Widget の manifest の `exclude` を加えた（`5dfca63`）。**`.rollback/` を持つ作業ツリーでは、この修正後も同じエラーで失敗する**（HEAD `fe45541` で確認）。クローンで、この `exclude` なしでも失敗したかは未確認。
- 未検証: UI テスト、Widget を含む実機動作、iCloud・CloudKit、VoiceOver、署名付きビルド。Xcode 26.3 での実行。
- 注意: ローカルに `.rollback/` がある作業ツリーでは `swift test` が失敗する。新規クローンで実行するか、`.rollback/` を一時的にリポジトリ外へ移す。

## テンキーWidgetのグレー表示ボタンでアプリを開かない（2026-10-27）

- 無効な登録・ページ送りボタンに `.disabled` を適用すると、タップがWidgetのアプリ起動へ渡る問題に対応。表示はグレーのまま、データを参照・変更せずアプリも起動しない `IgnoreWidgetTapIntent` でタップを受け止める。読み上げでは利用できない状態を伝える。有効な操作は既存のIntentを使用する。
- iPhone 12 mini / iOS 26.3 Simulatorで、金額ゼロ時の登録ボタンの中央・左右、先頭ページの「前へ」、末尾ページの「次へ」をタップし、アプリが前面へ出ず、金額・ページも変わらないことを確認。有効なページ送り・900円の登録・取消も成功した。
- Widget追加の自動操作が不安定だったため、テスト専用の `KAKEIBO_INLINE_WIDGET_TESTING` フラグで同じ製品用テンキー画面を既存Widget枠に表示してUIテストした。通常ビルドのWidget構成は変更しない。
- 署名付きビルド、iPhoneへの更新インストール・起動・プロセス継続を確認。変更前の全画面対応版は `.rollback/20261027-before-disabled-widget-fix/` に保存している。実機上でのタップ操作は未検証。

## Widgetからの全画面入力と復元ポイント（2026-10-27）

- 変更前に117ファイルのソースをアーカイブし、全ファイルのSHA-256を照合。直前に配備した署名済みアプリをコピーし、署名検証にも成功した。復元ポイントは `.rollback/20261027-before-fullscreen/`（Git管理対象外）。`restore-device.sh` で旧版を更新インストールできる。`restore-source.py` は既定で差分表示のみ、`--apply` で後続作業を退避して復元する。家計データやDBを巻き戻すものではない。
- 既存のWidget種別を全画面入力ランチャーへ変更し、小・中・大に対応。従来のテンキーWidgetも別種別で保持する。`personalkakeibo://quick-entry` の明示的な経路だけを受け付け、起動前に届いたURLも状態として保持する。
- 全画面入力は同じWidget下書き・保存・取消処理を使用する。入力途中を保持し、登録済みからの新規起動は次の入力を開始する。Widget側の選択画面が残っていても入力へ戻せる。失敗時は選択肢を再取得して入力を保持する。DB・バックアップ形式は変更していない。
- `swift test --disable-sandbox`: 63件成功、失敗0。URL経路の許可・拒否、下書き継続、保存・取消、登録済みからの再入力、無効化された選択肢の再取得を含む。最後の選択画面引継ぎ修正後に関連4件を再実行して成功した。
- iPhone 12 mini / iOS 26.3 SimulatorでWidgetからのコールド起動、全画面表示、64pt以上のキー寸法、金額・ジャンル・支払元の操作、保存・取消・再保存、履歴反映、ウォーム起動時の新規入力・入力途中保持をUIテストし成功した。[全画面の画像](images/quick-entry/fullscreen.png)を目視確認した。
- 通常プロジェクトの署名付きビルドとiPhoneへの更新インストールが成功。実機の画面操作・VoiceOver・他の編集シートを表示中の起動・横向きレイアウトは未検証。初回の起動要求は端末ロックで拒否されたが、解除後の再実行で全画面入力URLを指定したアプリ起動が成功した。

## アプリを開かずに支出を登録するWidget（2026-10-27）

- 大サイズのホーム画面Widgetに、テンキー・支出ジャンル・支払元のページ選択・登録・直前の取消を追加。App Intentはアプリを前面へ出さず実行し、端末認証を要求する。日付は保存時点、メモ空欄、節約可能オフ。複数配置は同じ入力状態を共有する。
- App Group内の共通SwiftDataストアへ切り替える。初回アプリ起動で旧ストアの全スナップショットをコピー・照合し、準備完了を公開する。旧ストアは端末内に保持し、失敗時に空の家計簿へ切り替えない。Widgetは準備完了まで登録しない。
- DB v4からv5へ軽量移行し、端末別のWidget状態と保存結果を保存する。JSONバックアップはv4を維持し、Widgetの操作状態を含めない。取引と口座記録・保存結果は同じSQLiteトランザクションで更新する。
- 入力セッションIDを取引IDとして固定し、再実行・連打・古いWidget操作で重複登録しない。取消後は新しいセッションへ移行する。取消は取引と口座記録が保存時と同じで、契約・返金・所有物・修理から参照されていない場合に限る。
- アプリとWidgetでプロセス間ファイルロックと新しいModelContextを使用し、古いスナップショットによる上書きを拒否する。Widgetでは全履歴をロードせず、対象取引・口座情報を読み込む。
- `swift test --disable-sandbox`: **59件成功、失敗0**（28.259秒）。Widget関連8件を含む。旧データ移行・中断後の再試行・元データ保持、現金／銀行／カード／未指定の保存と取消、保存／取消失敗時の巻き戻し、編集済み取引の取消拒否、古い操作の再実行、別プロセスによるロック排他、カテゴリ・口座のアーカイブ、端数のない整数金額の上限を確認した。
- iPhone 12 mini / iOS 26.3 Simulatorのホーム画面でUIテスト2件成功。通常文字70.016秒、アクセシビリティ最大文字56.448秒。アプリを終了してWidgetで金額入力・ジャンル選択・保存・取消・再保存し、アプリが前面に出ないことと履歴に1件だけ反映することを確認。最大文字で全数字キー・削除キーの操作可否、ジャンルのページ送り、支払元の選択、登録・取消を確認した。
- [入力画面](images/widget-entry/keypad.png)、[登録完了](images/widget-entry/registered.png)、[最大文字の入力](images/widget-entry/keypad-largest.png)、[最大文字の完了](images/widget-entry/registered-largest.png)を目視確認。長い支払元名は入力行で省略されるが、完了画面とアクセシビリティ名で識別できる。
- iPhone 12 miniへ更新インストールと起動が成功。実機の画面操作は未実施。
- 通常プロジェクトのWidget拡張を含む署名付き端末ビルド成功。アプリと拡張のInfo.plistで共通App Groupを確認。CloudKit構成生成スクリプトも一時ディレクトリ内で実行し、両ターゲットの共有領域・CloudKit設定の一致を確認した。UserDefaultsのアプリ内利用・App Group共有の利用理由を双方のPrivacy Manifestへ記載した。
- 実機でのWidget操作、VoiceOverの音声操作、ロック中の認証操作、CloudKit構成の2台同期は未検証。UIテストは同じソースの `project-localcheck.yml` を使用し、出力先が別ディレクトリのためInfo.plist・entitlementsを生成先にも配置して実行した。
- 任意の端末外バックアップは自動承認レビューに拒否されたため行っていない。元データを端末内に保持する移行方式を使用する。

## サブスクの一括確定・自動確定・履歴タグ（2026-10-26）

- 当月の未確定サブスクを予定額・支払日・契約のカテゴリ／支払元で一括記帳。件数・合計額を確認するアラートを表示する。全件を一度に保存し、予定の変更・確定済みを検知すると保存しない。
- 契約ごとの任意設定で定額サブスクを自動確定。起動・復帰・再読込時に当月の期日到来分だけを処理し、将来日・過去月・変動額・終了済み・設定オフを除外。アプリ終了中の定刻実行や送金は対象外。
- 既存の取引と支払予定・所有物・修理の関連を使い、履歴に管理タグを表示。契約は種類と契約名を併記する。設定は既存の契約JSONに任意項目として保存し、旧データの欠落値はオフとして扱う。
- `swift test --disable-sandbox`: 51件成功。タグの判定追加後に結合テスト6件を再実行し成功。一括処理の途中失敗で全件不変、再実行で重複なし、自動確定の対象期間・定額条件、設定のJSON往復・旧キー欠落時の読込を検証。
- iPhone 12 mini / iOS 26.3 SimulatorのUIテスト1件成功。一括確定のキャンセル／実行、実行後の無効化、履歴タグを確認。最初の確認ダイアログではキャンセルボタンの表示を検出できず、明示的なアラートに変更して成功した。[履歴タグの画像](images/subscription-payments/history-tag.png)を目視確認。
- 汎用iOS端末向けビルドと、修正後のiPhone向け署名付きビルドが成功。実機での画面操作は未検証。更新インストールも成功。起動要求は端末ロックにより拒否されたため、更新後の実機起動確認は未完了。

## 契約・固定費のカテゴリ別表示（2026-10-26）

- 契約の支出カテゴリごとに一覧を分け、上部に月額換算合計、カテゴリ内に小計を表示。終了済みは一覧に残し、合計対象外と明示する。解約予定は合計に含む。月額換算は既存の周期換算を使い、端数は合算後に表示時に丸める。実際の請求額とは異なる概算である旨を表示した。
- 管理タブのアイコンを `square.grid.2x2` に変更。
- `swift test --disable-sandbox`: 49件成功、失敗0。追加した計算テストで月払い・年払い・複数月払いの合算、終了済みの除外、解約予定の算入、空一覧、端数とInt64を超える合計を確認した。
- 通常プロジェクトの汎用iOS端末向けDebugビルド成功。今回の画面配置の実機目視確認は未実施。
- iPhone 12 mini向け署名付きビルド、更新インストール、起動が成功。

## add-subscription-service-picker（2026-10-26）

- 同梱カタログ14件を設計書と照合し、名称・順序・IDの一意性を確認。候補画面に通信・外部画像・保存処理の依存がないことをコードで確認した。名前へのBindingのみを渡し、保存形式は変更していない。
- `swift test --disable-sandbox`: 48件成功、失敗0（37.145秒）。保存失敗時の巻き戻し、ディスク再読込、バックアップ往復を含む。
- 通常の `PersonalKakeibo.xcodeproj` で `generic/platform=iOS`、署名なしのDebugビルド成功。
- `openspec validate add-subscription-service-picker --strict`: 成功。
- iPhone 12 mini / iOS 26.3 SimulatorのUIテスト4件が成功。初回案内・管理からの入口、14件への到達、空欄・空白・同名・別名の選択、置き換えの承認／キャンセル、一覧から戻る、手入力へのフォーカス、種類切り替え、既存契約編集での入口非表示を確認した。
- 金額・カテゴリ・支払元・周期・開始日・最初の支払日を選択前と比較し、置き換えキャンセル／承認の両方で一致。候補名と手修正した名前の保存・再起動後表示、金額未入力エラー後の入力保持、追加キャンセル後の契約・支払予定ゼロを確認した。
- 標準文字の初回案内テスト136.993秒、入力保持・保存テスト438.344秒、手修正・再起動テスト101.900秒、最大文字テスト122.089秒。別実行で計4件成功、失敗0。初回の検証で手入力への復帰時にフォーカスが反映されない問題を検出し、候補画面の終了後にフォーカスを設定するよう修正した。再実行でキーボード表示と直接入力を確認した。テストのスクロール対象・テスト間依存も修正した。
- [標準文字](images/subscription-service-picker/standard.png)、[アクセシビリティ最大文字](images/subscription-service-picker/accessibility-largest.png)、[最大文字の一覧下端](images/subscription-service-picker/accessibility-largest-bottom.png)を目視確認。長い名称は折り返され、最下部のAmazonプライムまで選択できた。
- UIテストは `project-localcheck.yml` から生成した同じアプリソースの構成で実行。実機操作・VoiceOverの音声操作は未検証。

## 設定タブの独立と管理内のリマインダー（2026-10-26）

- `swift test --disable-sandbox`: 48件成功、失敗0。通知を開いたときに管理タブが選ばれてリマインダーへの遷移状態になることと、繰り返しても同じ画面が増えないことを既存の通知テストで確認。
- 標準の `PersonalKakeibo.xcodeproj` を汎用iOS端末向け・Debug・署名なしでビルドし、`BUILD SUCCEEDED` を確認。
- iPhone 12 mini / iOS 26.3 SimulatorのUIテスト2件が成功、失敗0。タブが入力・履歴・ホーム・管理・設定の5つであること、設定が独立して開くこと、管理の5項目と戻る動作、初回契約・所有物作成のキャンセル後の管理タブ選択、保存・再起動を確認。添付画像「管理と独立した設定タブ」も目視確認した。
- UIテストは同じアプリソースを参照する `project-localcheck.yml` 構成で実行。通知の実配信と実機での通知タップは未実施。
- 管理画面の名称・説明・並び順の整理や件数・金額の表示は改善案として提案中。この検証では、承認済みのタブ構成と通知からの導線変更を対象とした。

## 管理と設定入口の分離（2026-10-26）

- `swift test --disable-sandbox`: 48件成功、失敗0。既存の保存・復元・財務計算テストを含む。
- 標準の `PersonalKakeibo.xcodeproj` を汎用iOS端末向けのDebug構成・署名なしでビルドし、`BUILD SUCCEEDED` を確認。
- iPhone 12 mini / iOS 26.3 Simulatorで、更新したUIテスト2件の成功を確認。初回の契約・所有物追加とキャンセル後の管理タブ、管理一覧の4項目、設定の歯車からの往復、5タブの維持、ホーム表示、契約・所有物の入力保持と保存、再起動後の所有物保持を確認した。
- 最初の寸法検証で標準ツールバースタイルによる高さ36ptへの縮小を検出し、表示スタイルを修正した。設定ボタンの幅・高さ44pt以上とアクセシビリティ名「設定」をUIテストで確認。座標の丸め誤差に対する寸法判定の許容差は0.01pt。
- 保存フローテストは73.095秒で成功。ナビゲーションテストは丸め誤差の判定補正後に単独で再実行し、81.311秒・失敗0で成功した。成功したテストの添付画像「管理と右上の設定」で、4項目・右上の歯車・5タブの配置を目視確認した。
- UIテストは `project-localcheck.yml` の同じアプリソースを使用する構成で実行。実機での画面操作とVoiceOverの音声操作は未実施。

## fresh-start-menu-and-product-readiness（2026-10-26）

- `swift test --disable-sandbox`: 48件成功、失敗0。初回表示判定、案内完了の再生成後保持、既存データによる案内抑止、契約・所有物の保存失敗時の巻き戻し、旧取込履歴付き v4 ストアの再読込と JSON 往復・復元プレビュー・CSV を含む。
- iOS 汎用端末向けビルド: 成功。`LifeCostIntegration` の保存形式用依存を維持した構成。
- iPhone 17 Pro / iOS 26.3 Simulator の UI テスト2件が成功。初回の収支・契約・所有物入口、キャンセル後の通常画面、5つのメニュー移動先からの復帰、既存4タブからメニューへの移動、旧取込ボタンがないことを確認。ホームの集計・口座・予定・期限表示、契約・所有物エディタの入力保持とエラーアラート、保存後の一覧、再起動後の所有物保持も確認。
- `PersonalKakeibo/` と `Package.swift` の参照検索で `SharedPaymentFile`、`previewLegacy`、`importLegacy`、旧 LifeCost の画面と Use Case への参照がないことを確認。起動時に共有ファイルを開く経路がなく、旧ファイルの存在のみでは読込・案内・データ変更は発生しない。家計簿自身の JSON 復元経路は維持。

## 統合家計簿（DB / JSON v4）

2026-10-23、通常の `PersonalKakeibo.xcodeproj` を接続済みの iPhone 12 mini 指定で署名付きDebugビルドし、`BUILD SUCCEEDED` を確認した。端末への更新インストールと起動も成功し、プロセスの継続を確認した。更新前にアプリのSwiftDataストアと設定を `/tmp/personal-kakeibo-iphone-preupdate/` へ退避した。起動後のストアは整合性検査が `ok` で、v4の `ZSTOREDFINANCESTATE` テーブルが追加されていた。更新前後で取引17件、カテゴリ9件、予定関連2件、節約フラグ8件が一致した。画面の操作・表示は未確認。

2026-10-23 に `swift test --disable-sandbox` で50件成功、失敗0。既存の家計簿テストに加え、口座・カード利用と引落、返金、予定の実額確認と二重記録防止、予定の期間延長、記録済み取引の参照保護、実質コスト配分、旧LifeCost JSON取込、v3ストアのv4移行、JSON v4往復を確認した。SwiftDataのテスト用ストアと架空データを使用した。

iPhoneOS向けのSwiftUIを含む確認用プロジェクトも署名なしでビルド成功した。`project-localcheck.yml` から `/tmp` に生成したプロジェクトで、同梱した `LocalPackages/` のソースを直接コンパイルした。制限環境では通常プロジェクトのSwiftPM診断キャッシュへ書けずパッケージ解決で停止したが、通常のMac環境からの実機ビルドでは解決した。実機UIとCloudKitの端末間同期は未確認。

検証日: 2026-10-12。環境: macOS、Xcode 26.3 (17C529)、Swift 6.2.4、iPhoneOS SDK 26.2。


## 金額全消去・00入力・項目別予算通知（2026-10-12）

- `swift test --scratch-path /tmp/personal-kakeibo-build --disable-sandbox`（既存手順のモジュールキャッシュ環境変数を使用）は32件成功、失敗0。
- 追加3件で、00入力と19桁制限、全消去後のメモ・日付・ジャンル保持、28/29/30/31日の日割り、日額優先、端数切り捨て、未設定、最大金額を検証。
- 代替通知サービスで項目別の名前・概算額・安定した識別子、月変更時の再計算、予算通知オフ・解除、アーカイブによる除外、繰り返し収支の独立した確認通知を検証。
- `/tmp/kakeibo-input-reminders-project` に `project-buildcheck.yml` から確認用プロジェクトを生成。署名なし・Asset Catalogを除外したiPhoneOSビルドは成功。通常構成のビルドは `No available simulator runtimes for platform iphonesimulator` により `CompileAssetCatalogVariant` で失敗した。
- 新旧の予約整理と項目・時刻枠ごとの繰り返し予約を実装。通知予約数を64件以内に抑えるため、超過時は対象項目または時刻枠を減らす案内を表示する。OSへの予約・取り消しと配信は実機では未検証。
- スワイプの判定範囲・方向・閾値とVoiceOverアクションを実装したが、実機UI検証は未実施。確認手順は `docs/device-validation.md` に追加。
- 月額予算からの概算は起動・復帰時に更新する。未起動で月をまたいだ場合は次回起動まで前回の概算額を繰り返し通知する。

検証ログ: `/tmp/kakeibo-input-reminders-tests.log`、`/tmp/kakeibo-input-reminders-code-ios.log`、`/tmp/kakeibo-input-reminders-ios.log`。

## 入力・予算・リマインダー追加（2026-10-12）

最終の `swift test` は29件成功、失敗0。既存15件に14件の検証を追加した。

- Core Dataの変更通知をバックグラウンドから送信し、コールバックがMainActorへ移って画面更新することを確認。
- ViewModelから30回連続保存し、入力消去・取引件数・残額を確認。save前の障害注入では入力が保持され、追加レコードがrollbackされる。
- 初期ジャンルのViewModel再生成後の保持、収支区分ごとの独立性、アーカイブ時の代替選択。
- 日額・月額予算、日本時間の開始・終了境界、予算超過、編集・削除の再計算、未設定、集計オーバーフロー。
- 毎日・毎週・毎月の期日、閏年・月末補正、未処理予定の表示、無効化、スキップ。
- 繰り返し収支と処理済み状態を一括保存し、失敗時の両方のrollbackと二重記録・二重スキップの拒否を確認。
- v1のディスクストアにカテゴリ・取引・予算を保存してv2へ移行。既存値の保持と、新しい予算・予定・処理状態の再読み込みを確認。
- v2 JSONの全項目往復・復元・再追加、従来v1 JSONの読み込み、新データを保持した追加復元。
- 通知枠の上限・重複時刻拒否・全枠停止、通知対象のアーカイブ時の停止、通知を開くコールバックによるタブ遷移を代替サービスで確認。

追加後のアプリ全体のiPhoneOSビルドも署名なし・Asset Catalogを除外した確認用構成で成功。確認用プロジェクトは `/tmp` に生成し、通常のプロジェクトはアイコンと既存の署名Teamを保持した構成にしている。

```sh
mkdir -p /tmp/kakeibo-update-project
xcodegen generate --spec project-buildcheck.yml --project /tmp/kakeibo-update-project
xcodebuild -project /tmp/kakeibo-update-project/PersonalKakeibo.xcodeproj -scheme PersonalKakeibo -sdk iphoneos -destination 'generic/platform=iOS' -derivedDataPath /tmp/kakeibo-update-ios CODE_SIGNING_ALLOWED=NO OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' build
```

SwiftDataモデルのinitを直接代入に変更し、ローカル保存通知による余分な再取得を除去した。MainActor内で作られたCombineのsinkコールバックは、Swift 6でバックグラウンド通知を受けると実行スレッド検査で停止する可能性がある。コールバックを明示的な `@Sendable` にして、画面更新だけをMainActorへ移した。

同じ構造の最小コードを `/tmp/kakeibo-actor-notification-probe.swift` に用意し、Swift 6でコンパイルして確認した。修正前のコールバックはバックグラウンド通知でsignal 4（終了コード132）となり、`@Sendable` を付けた同じコードは終了コード0で `BACKGROUND_CALLBACK_COMPLETED` を出力した。これは元の通知経路にクラッシュ条件がある証拠であり、報告された実機のクラッシュスタックとの一致を確認したものではない。保存の各段階は `PersonalKakeibo` subsystemの `Entry` / `Persistence` categoryにログを記録する。金額・メモなどの家計情報はログに含めない。

実機のクラッシュ記録はこの環境に見つからず、終了の原因は断定していない。CoreSimulatorServiceに接続できず、CoreDeviceServiceの初期化もタイムアウトしたため、実機での終了解消、スワイプ・長押し・カレンダーUI、許可ダイアログ、OS通知配信、通知からのコールド起動は未検証。新エンティティのCloudKit同期と端末間の同時処理も未検証であり、2台での同時記帳の一意性を保証するものではない。

UserDefaultsへの初期ジャンル・時刻の保存には、[Appleの利用理由CA92.1](https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacyaccessedapitypes/nsprivacyaccessedapitypereasons?language=objc)をPrivacy Manifestに宣言した。

## 初回版（追加前）の検証

## 実行結果

`swift test`で15件成功、失敗0。Domain 4件、SwiftData・ファイル形式・Applicationの結合テスト11件。テストの家計情報は架空。

| 検証 | 結果 |
| --- | --- |
| ASCII数字、ゼロ・負数・小数・Int64範囲外の拒否 | 成功 |
| 集計のオーバーフロー、開始を含み終了を除外、空一覧 | 成功 |
| 日本時間の年月、閏年2月、不正年月の拒否 | 成功 |
| 取引の保存・編集・削除、ID・createdAt保持 | 成功 |
| アーカイブ後の既存参照保持と新規入力拒否 | 成功 |
| 予算の未設定・保存・更新、カテゴリ名とメモ制限 | 成功 |
| ディスクストアの再読み込み | 成功 |
| JSON全値・小数秒の往復、CSVの引用符と改行 | 成功 |
| JSONの未知バージョン、UUID重複、参照不正、小数金額の拒否 | 成功 |
| 同一バックアップの再追加、追加の競合拒否、上書きプレビュー | 成功 |
| プレビュー後に状態が変わった場合の拒否 | 成功 |
| save直前の障害注入で一括更新がrollbackされる | 成功 |
| 同じ論理IDの表示統合と物理レコード保持 | 成功 |
| 10,000取引のJSON出力・読込・プレビュー・一括保存 | 成功、4,049,324 bytes、約5.85秒 |

10,000件の処理は当初約26.9秒だった。日時フォーマッタの再利用とID索引によるマージにより約5.85秒に短縮した。数字はMacのテスト用メモリストアでの1回の実測であり、実機の応答性・メモリ量を保証しない。アプリではファイル読み込み・変換をバックグラウンドTaskで実行し、一括保存はMainActorで行う。

## ビルドと環境制約

iPhoneOS向けのアプリ、Domain、Applicationのコード全体は、署名なし・アイコンカタログを除外した確認用構成でビルド成功した。Privacy Manifestも含む。確認用構成は `project-buildcheck.yml`、最終のXcodeプロジェクトは通常の `project.yml` から再生成している。

```sh
xcodegen generate --spec project-buildcheck.yml
xcodebuild -project PersonalKakeibo.xcodeproj -scheme PersonalKakeibo -sdk iphoneos -destination 'generic/platform=iOS' -derivedDataPath /tmp/kakeibo-ios-build CODE_SIGNING_ALLOWED=NO OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' build
xcodegen generate
```

この環境ではCoreSimulatorServiceに接続できない。通常構成のAsset Catalogコンパイルは「No available simulator runtimes for platform iphonesimulator」で失敗した。アイコン画像とカタログは用意しているが、そのコンパイルとSimulator起動は未確認。制限環境でSwiftマクロを実行するため、検証コマンドではコンパイラの `-disable-sandbox` を指定した。これはリリース用プロジェクト設定には追加していない。

SwiftDataテスト中にOSのstore changed通知登録の権限警告が出た。ローカル保存・復元テストは成功しているが、同期通知の到達性を検証した結果としては扱わない。

## 残る確認

実際のApple Developer Team、Bundle ID、CloudKit Containerは未提供のため、iCloudを有効にした署名・接続は未実施。標準構成は端末内保存。CloudKit設定用生成スクリプトと未ログイン等の状態案内は実装している。

AC01、AC04、AC09〜AC11、AC17、AC18のUI・2台実機部分、共有UI、初期化失敗の画面、実機での保存エラー、CloudKit本番スキーマは未検証。AC15の障害注入はsave直前に例外を発生させる試験であり、ディスク障害そのものの再現ではない。AC20は初版スキーマのため未適用。

MVPの受け入れ完了・本番同期保証・配布完了とは扱わない。続きは [実機確認手順](device-validation.md) に従う。
