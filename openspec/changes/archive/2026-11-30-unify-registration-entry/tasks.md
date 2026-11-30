# Tasks

## 1. 前提の整理

- [x] 1.1 未アーカイブの4変更（`add-subscription-service-picker`、`fresh-start-menu-and-product-readiness`、`make-settings-tab-and-clarify-management`、`separate-management-settings-entry`）をアーカイブし、`openspec/specs/app-navigation/spec.md` が作られたことを確認する。そのうえで、管理一覧の入口の要件を MODIFIED する差分（名称「サブスク・分割払い・保険」）を、この変更の `specs/app-navigation/spec.md` に追加し、`openspec validate unify-registration-entry --strict` が成功する

## 2. Domain

- [x] 2.1 `ContractFilter`（すべて／サブスク／分割・借入／保険・その他）と契約の種類との対応を Domain に追加する。種類ごとの振り分けのテストを `Tests/PersonalKakeiboDomainTests/` に追加し、`swift test --filter PersonalKakeiboDomainTests` が成功する

## 3. 登録の入口

- [x] 3.1 `RegistrationRoute` と `KakeiboViewModel.registration`、`contractFilter` を追加し、`ContentView` のルートで入力画面をシート表示する。初回案内の `welcomeDestination` と管理タブへの強制切り替えを削除し、分割払いを選べるようにする。`FreshStartNavigationUITests` を更新し、`xcodebuild test` が成功する
- [x] 3.2 管理タブの先頭に「すぐ登録」を、ホームと管理のルートに「＋」メニューを追加する。UI テストで、管理タブとホームから1タップで各入力画面が開くこと、キャンセルで何も保存されないこと、保存後に元の画面へ戻ることを確認する
- [x] 3.3 管理メニューの名称を「サブスク・分割払い・保険」に改める。`InstallmentRegistrationUITests`、`SubscriptionServiceSelectionUITests` の名称と入口を更新し、`xcodebuild test` が成功する

## 4. 契約一覧

- [x] 4.1 契約一覧に種類の絞り込みと種類別の見出しを追加し、分割払いの行に残り回数・次回の支払日と金額を最初の行で出す。UI テストで、絞り込み後も月額換算の合計が変わらないこと、空の種類の導線が出ることを確認する

## 5. 実機確認と記録

- [x] 5.1 PR のブランチを実機にインストールし、管理タブとホームからの各入口、初回案内（新規インストール）、契約一覧の絞り込みを確認する。最大の文字サイズと VoiceOver で、新しい操作が押せて読み上げられることを確認する。結果を PR に記録し、先頭コミットに `device-verified` を付ける

## Workflow follow-up

- PR は `add-ui-test-ci` の設定どおり、CI と `device-verified` の成功後にマージする。
- マージ後、レビューを経てこの変更をアーカイブする。
