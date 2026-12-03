# フォワードエンジニアリング資料

この資料は、このリポジトリのコードを見たことのない iOS エンジニアが、同じ振る舞い・同じ保存形式・同じ計算規則のアプリを作り直せるように、必要な情報を一か所に集めたものです。記述の根拠は、`main` のコード（`PersonalKakeibo/`、`PersonalKakeiboWidget/`、`LocalPackages/`、`Tests/`、`project.yml`、`Config/`、`.github/workflows/ci.yml`）です。

## 原本と、この資料の関係

| 種類 | 原本 | この資料での扱い |
|---|---|---|
| 要件（何をしなければならないか） | `openspec/specs/<機能>/spec.md` | 複製しない。各文書から原本へリンクする |
| 設計の判断の経緯 | `openspec/changes/archive/*/design.md`、`docs/decisions/` | 必要な箇所からリンクする |
| 初期の開発仕様 | `docs/development-specification.md` | 複製しない。コードと異なる点は、各文書に注記する |
| 実装の事実（型・規則・保存形式・画面・ビルド） | コード | この資料に、コードの場所を添えて書く |

コードとこの資料が食い違うときは、コードが正しい。食い違いを見つけたら、この資料を直す。コードから読めない事項は、各文書の「未確定・コードから読めない事項」に書いてある。

## 読む順番

| 順 | 文書 | 内容 |
|---|---|---|
| 1 | [01-system-overview.md](01-system-overview.md) | 目的、範囲、対応 OS、機能の一覧、用語集 |
| 2 | [02-architecture.md](02-architecture.md) | ターゲット・モジュール、層の規則、状態の流れ、権限・設定 |
| 3 | [03-domain-model.md](03-domain-model.md) | すべてのドメインの型、項目、不変条件、関係図 |
| 4 | [04-business-rules.md](04-business-rules.md) | 金額・月・集計・配分・分割払い・ボーナス・予定の生成・検証・取り消しの規則 |
| 5 | [05-persistence-and-backup.md](05-persistence-and-backup.md) | SwiftData のスキーマと移行、共有ストアとロック、CloudKit、バックアップの形式 |
| 6 | [06-use-cases.md](06-use-cases.md) | すべての操作の前提・状態の変化・原子性・エラー |
| 7 | [07-screens-and-navigation.md](07-screens-and-navigation.md) | 画面と遷移、各画面の項目と操作、アクセシビリティ識別子 |
| 8 | [08-widget-and-notifications.md](08-widget-and-notifications.md) | ウィジェット、App Intents、通知・リマインダー |
| 9 | [09-errors-and-messages.md](09-errors-and-messages.md) | すべてのエラーと表示文言 |
| 10 | [10-build-test-ci-release.md](10-build-test-ci-release.md) | 環境、署名、ビルド、テスト、CI、マージの条件、リリース |
| 11 | [11-traceability.md](11-traceability.md) | 要件 → 実装 → テスト → 実機確認 → Issue の対応表 |

## 作り直すときの進め方

1. 01・02 で全体の構成を決める。
2. 03・04 を Domain の純粋な型と関数として実装し、`Tests/PersonalKakeiboDomainTests/` の例で確かめる。
3. 05・06 で保存と操作を実装し、`Tests/PersistenceTests/` で確かめる。保存形式（バックアップの JSON）は、既存のバックアップを読めるよう、05 のとおりに合わせる。
4. 07〜09 で画面・ウィジェット・文言を実装し、`Tests/UITests/` の識別子に合わせる。
5. 10 の手順でビルド・テスト・CI を整え、11 で要件の漏れを確かめる。

## この資料の更新

- 機能を変える PR では、該当する文書も同じ PR で直す。
- 要件の追加・変更は OpenSpec の変更で行い、この資料には要件の本文を書かない。
- 作成日: 2026-12-03（`main` の `9ada034` 時点）。未マージの PR #52（分割払いの登録画面のキーボード）と #54（最大の文字サイズでの表示）は含まない。
