# Spec Delta

## MODIFIED Requirements

### Requirement: Visible automated checks
GitHub Actions は PR と既定ブランチへの push で、自動テスト、署名不要の iOS Simulator ビルド、および iOS Simulator での UI テストを実行し、失敗をチェック結果として公開しなければならない（SHALL）。

#### Scenario: A pull request fails validation
- **WHEN** PR でパッケージテスト、アプリと Widget を含む Simulator ビルド、または UI テストが失敗する
- **THEN** PR から該当チェックの失敗を確認でき、自動で配布したり Git タグを作成したりしない

#### Scenario: Automated checks pass
- **WHEN** 自動テスト、Simulator ビルド、UI テストが成功する
- **THEN** 当該チェックの成功を確認できるが、署名・実機・CloudKit の検証済みを意味しない

## ADDED Requirements

### Requirement: マージ前の実機確認
既定ブランチへのマージは、プルリクエスト、CI の必須チェックの成功、コミットステータス `device-verified` の成功、既定ブランチへの最新化を要求しなければならない（SHALL）。`device-verified` は、人が実機で確認した後に、PR の先頭コミットへ付けなければならない（SHALL）。自動処理が `device-verified` を付けてはならない（MUST NOT）。

#### Scenario: 実機確認後にコミットを追加する
- **WHEN** `device-verified` を付けた PR に新しいコミットを push する
- **THEN** 新しい先頭コミットには `device-verified` がなく、再確認までマージできない

#### Scenario: 既定ブランチが進んだ
- **WHEN** PR の確認後に、別の PR が既定ブランチへマージされる
- **THEN** PR は最新化が必要になり、最新化後のコミットで CI と `device-verified` を再度満たすまでマージできない

#### Scenario: 実機確認が済んでいない
- **WHEN** CI が成功しているが `device-verified` がない PR をマージしようとする
- **THEN** マージはブロックされる

### Requirement: 実機確認の記録
PR は、実機確認を行った端末と OS のバージョン、確認した操作、確認していない項目を、PR テンプレートの「受け入れ条件と検証結果」と「未検証の項目」に記録しなければならない（SHALL）。`device-verified` を付ける手順は、`CONTRIBUTING.md` に書かなければならない（SHALL）。

#### Scenario: レビュー担当者が確認内容を調べる
- **WHEN** レビュー担当者が `device-verified` の付いた PR を開く
- **THEN** 確認した端末・OS、操作、未確認の項目を PR の本文から特定できる
