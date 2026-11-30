# Proposal

## Why

登録の入口が深く、分割払いは探しても見つからない。現在のコードで確認した事実は次のとおり。

- 分割払いの登録は 管理タブ → 契約・サブスクリプション・保険 → 「分割払いを登録」の3手順で、入口は契約一覧の先頭の「契約を追加」と同じ並びのボタンだけ。管理メニューのどの名称にも「分割」がない。
- 登録済みの分割払いは、契約一覧の「支出カテゴリ別」の見出しに混ざり、探せない。
- 初回案内は、サブスクと所有物の追加だけで、分割払いがない。選ぶと、管理タブへ強制的に切り替わる。

## What Changes

- 管理タブの先頭に「すぐ登録」（サブスクを追加／分割払いを登録／所有物を追加）を置く。
- ホームと管理タブのルートに「＋」メニューを置く。現在のタブと画面の位置を変えずに入力画面を開く。
- 初回案内に分割払いを加え、管理タブへの強制切り替えをやめる。
- 契約一覧に種類の絞り込み（すべて／サブスク／分割・借入／保険・その他）を置き、種類別の見出しで表示する。分割払いの行は、残り回数と次回の支払日・金額を先頭に出す。
- 管理メニューの名称を「サブスク・分割払い・保険」に改める。

## Capabilities

### New Capabilities
- `registration-entry-points`: 管理・ホーム・初回案内から契約・分割払い・所有物の登録を1タップで始める入口と、契約一覧の種類絞り込み・名称。

### Modified Capabilities
- `app-navigation`: 管理一覧の契約の入口の名称を変える。この要件は、未アーカイブの `separate-management-settings-entry` が定義している。先にその変更をアーカイブして主 spec に反映した後、この変更に MODIFIED の差分を追加する（tasks.md の 1.1）。

## Impact

- 画面: `ContentView.swift`（ルートのシート、ホーム、初回案内）、`FinanceHubView.swift`（`MenuView`）、`FinanceContractsView.swift`（絞り込み、行の表示）。
- ビューモデル: `KakeiboViewModel` に登録の入口の状態 `registration` と、絞り込みの状態 `contractFilter`。Domain に `ContractFilter`。
- 保存形式・JSON バックアップ: 変更なし。
- テスト: `FreshStartNavigationUITests`、`InstallmentRegistrationUITests`、`SubscriptionServiceSelectionUITests` を入口と名称に合わせて更新する。
- 前提: `add-ui-test-ci` がマージ済みであること。未アーカイブの変更（`add-subscription-service-picker`、`fresh-start-menu-and-product-readiness`、`make-settings-tab-and-clarify-management`、`separate-management-settings-entry`）が先にアーカイブされていること。
- 後続: `quick-subscription-registration`（サブスクの入口の遷移先を差し替える）と `home-commitment-overview`（`contractFilter` を使う）が、この変更に依存する。
