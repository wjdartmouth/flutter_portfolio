# Flutter Portfolio

**Author:** Jian Wang
**Goal:** Mid-level mobile developer roles in Japan (applications from ~May 2027)
**Readiness target:** Interview-ready by **15 February 2027**, with a polish buffer to 28 February
**Repo:** [wjdartmouth/flutter_portfolio](https://github.com/wjdartmouth/flutter_portfolio) (private until closer to applications)
**License:** MIT

Five production-shaped Flutter apps, each built for iOS and Android from one codebase. This is a deliberate portfolio for hiring conversations: a consistent architecture, real persistence or networking where the app needs it, explicit loading / empty / error states, tests, and decisions you can defend in an interview.

A sibling native portfolio lives at [wjdartmouth/mobile-dev-portfolio](https://github.com/wjdartmouth/mobile-dev-portfolio). These five apps are not ports of that set. They are chosen to show Flutter-specific strengths.

---

## 採用担当向けサマリー（日本語）

| 項目 | 内容 |
|------|------|
| **目的** | 日本のミドルレベル向けモバイルエンジニア職（目安: 2027年5月頃から応募） |
| **準備完了目標** | **2027年2月15日**までに面接で語れる完成度（同月末まで磨きの余裕） |
| **構成** | Flutter アプリ **5本**（各アプリを iOS / Android で起動） |
| **技術** | Flutter 3 / Dart 3 · Material 3 · Riverpod · `go_router` · Drift / Dio などアプリごとの追加ライブラリ |
| **方針** | デモ止まりではなく、永続化・ネットワーキング・通知・アクセシビリティ・テスト／CI まで段階的に厚くする |
| **ロードマップ** | 詳細は [ROADMAP.md](ROADMAP.md)（2026年11月 → 2027年2月） |

このリポジトリは 2026年11月10日に計画とフォルダ構成で初期化しています。FocusTrack のコア実装は同日に入り、2026年11月12日にモーションとアクセシビリティの磨き、2026年11月16日に編集プレビュー・テーマ付きローディング・週表示の遷移、2026年11月19日にテーマ選択・書体見本・テーマ切り替えアニメーションと詳細画面への Hero 遷移、2026年11月23日に習慣の並べ替え、スワイプでの削除と取り消し、28日履歴のタップ修正、2026年11月26日に詳細画面からの削除の取り消しと、月曜始まりで今週の日曜までを含む4週間の履歴グリッドを追加しています。2026年11月30日に、開始前の日と今日より先の日を履歴グリッド上で塗り分け、凡例に Not started を加え、月曜から日曜の曜日ラベルを置いて、FocusTrack のフェーズを完了しています。2026年12月3日に Recall のコア（デッキとカードの作成・編集・削除、SM-2 の復習、セッション要約、統計、`/decks/:id` へのディープリンク）を入れました。2026年12月7日に、直前の評価の取り消し（要約画面からも）、途中の復習の再開、デッキとカード削除の取り消し、カード編集中のプレビューと文字数を追加しています。2026年12月10日に、セッション要約から戻るとデッキ詳細へ移ること（Undo は最後のカードへ戻る）と、カード一覧のスワイプ削除と取り消しを追加しています。2026年12月14日に、Riverpod で保持するデッキの検索・絞り込み・並べ替え、デッキ一覧でのスワイプ削除と取り消し、デッキとカードのフォームでの未保存の変更の確認とキーボード操作、デッキ内のカードの追加・削除に追従する復習セッションを加え、Recall のフェーズを完了しています。2026年12月17日に FieldNotes のコア（Drift によるローカルデータベースとリポジトリ層、タグ付きノート、論理削除と取り消し、SQLite FTS5 の全文検索と一致箇所のハイライト、タグの一覧・名前変更・削除、テーマ設定と保存状況の表示）を入れました。2026年12月21日に、スキーマを v1 から v2 へ上げる移行（ノートとタグの revision、一覧用インデックス）、Recently Deleted からの復元と完全削除、ノートの並べ替えの保存を加えました。2026年12月24日に、設定の Backup からのジャーナルのバックアップ作成と復元、編集中の未保存ドラフトの復元、スキーマを v2 から v3 へ上げる移行（note_drafts テーブルの追加）を加えました。2026年12月28日に、検索履歴の保存（recent_searches テーブルと v3 から v4 への移行）、設定の Storage からの全文検索インデックスの再構築、ノートの Markdown コピーを加えました。2026年12月31日に、ノートの変更前の内容を保存するバージョン履歴（note_versions テーブルと v4 から v5 への移行）と、編集画面から以前のバージョンを確認して復元する機能を加えました。FieldNotes の期間は 2027年1月4日まで続きます。EdPath と SessionBoard は未着手です。スクリーンショットは 2027年2月の磨き期間まで待ちます。

---

## Who this is for / career goal

| | |
|--|--|
| **Audience** | Recruiters and hiring engineers evaluating mid-level mobile candidates in Japan |
| **Career target** | Mid-level Flutter / mobile roles (May 2027 applications) |
| **Portfolio deadline** | Feature-complete, screenshots, and interview notes by **15 February 2027** |
| **Languages** | Product UIs English-first, with room for Japanese localization; docs English-primary with a JP hiring summary |

This repo exists so a hiring manager can open it, run an app in under 15 minutes, and have a concrete technical conversation — not a slide deck of screenshots alone.

---

## Apps at a glance

| App | Product pitch | What it shows | Window | Status |
|-----|---------------|---------------|--------|--------|
| **FocusTrack** | Habit and study tracker | Polished UI, theming, and animation | 10–30 Nov 2026 | Core complete; motion polish on 12 Nov 2026; edit preview, themed loading, and week transitions on 16 Nov 2026; theme picker, look specimen, theme motion, and habit heroes on 19 Nov 2026; habit reorder, swipe-to-delete undo, and a tappable history grid on 23 Nov 2026; detail-delete undo and a week-aligned four-week history grid on 26 Nov 2026; distinct not-started and upcoming history-grid states, a Not started legend swatch, and Monday–Sunday weekday headers on 30 Nov 2026. Phase complete on 30 Nov 2026. Screenshots wait for the February polish pass |
| **Recall** | Spaced-repetition flashcards | State management, navigation, and forms | 1–14 Dec 2026 | Core started 3 Dec 2026: deck and card create, edit, and delete; a documented SM-2 review; session summary; stats; `/decks/:id`. 7 Dec 2026 polish: undo the last rating (including from the session summary), resume an in-progress sitting, undo deck and card deletion, and a live card preview with character counts. 10 Dec 2026 polish: system and app bar back from the session summary return to deck detail, and a card on deck detail can be swiped away with undo. 14 Dec 2026: deck search, filter, and sort kept in Riverpod; swipe-to-delete a deck on the deck list with undo; an unsaved-changes guard and keyboard focus on the deck and card forms; a review sitting that follows cards added or deleted in its deck. Phase complete on 14 Dec 2026. FieldNotes starts 15 Dec 2026. Screenshots wait for the February polish pass |
| **FieldNotes** | Offline-first learning journal | Local database and persistence | 15 Dec 2026 – 4 Jan 2027 | Core started 17 Dec 2026: a Drift (SQLite) database behind a repository; notes with tags, pin, and soft delete with undo; SQLite FTS5 full-text search with highlighted results; tag browsing, renaming, and deletion; Settings with a persisted theme mode and storage counts. 21 Dec 2026 polish: a v1 → v2 migration with a revision counter and list indexes, Recently Deleted with restore and permanent purge, and a persisted note sort order. 24 Dec 2026 polish: journal backups with restore under Settings → Backup, unsaved editor draft recovery, and a v2 → v3 migration adding `note_drafts`. 28 Dec 2026 polish: persisted recent searches with a v3 → v4 migration, an FTS5 index rebuild under Settings → Storage, and Copy as Markdown in the note editor. 31 Dec 2026 polish: local note version history with a v4 → v5 migration adding `note_versions`, a snapshot saved before a note's title, body, tags, or pin changes (newest 20 per note), and Version history in the editor to read and restore an earlier version. In progress through 4 Jan 2027. Screenshots wait for the February polish pass |
| **EdPath** | College and career explorer | Networking, APIs, and caching | 5–18 Jan 2027 | Not started |
| **SessionBoard** | Counseling session scheduler | Notifications, calendar, and device features | 19 Jan – 1 Feb 2027 | Not started |

Per-app notes live in each folder under [`apps/`](apps/).

---

## Shared stack

One core stack across all five apps keeps the portfolio coherent. Each app adds only the libraries it needs to prove its pillar.

- Flutter 3 and Dart 3, Material 3, light and dark themes, and a shared typography and spacing language
- `go_router` for navigation
- Riverpod for state
- `freezed` and `json_serializable` for models
- Feature-first folders: presentation, domain, and data stay separate, with no business logic in widgets
- Unit and widget tests on core logic; golden tests on FocusTrack, where UI is the point
- GitHub Actions for analyze, test, and build, added as each app lands

Cross-cutting notes: [docs/architecture.md](docs/architecture.md).

---

## What each app proves in an interview

| App | Prove you can… |
|-----|----------------|
| **FocusTrack** | Design a distinctive Flutter UI: theming, motion, custom widgets, and accessibility without sacrificing structure. |
| **Recall** | Own a clear state model for a multi-step flow (decks, review sessions, forms) with `go_router` and Riverpod. |
| **FieldNotes** | Build an offline-first data layer with Drift, a repository, search, and an architecture that could accept sync later. |
| **EdPath** | Ship a networking stack: Dio, caching, timeouts and retries, and honest loading / empty / error / offline UI. |
| **SessionBoard** | Integrate with the device: local notifications, time zones, and calendar export or device calendar writes. |

---

## How to open and run

Once an app has been generated, from the repo root:

```bash
cd apps/focus_track   # or recall / field_notes / ed_path / session_board
flutter pub get
flutter run
```

Requires the current stable Flutter SDK, plus Xcode (iOS) or Android Studio / an emulator (Android). Each app README will list any extra setup when that app is added.

---

## Repository layout

```
apps/
  focus_track/      # habit and study tracker
  recall/           # spaced-repetition flashcards
  field_notes/      # offline-first learning journal
  ed_path/          # college and career explorer
  session_board/    # counseling scheduler
docs/
  architecture.md
  screenshots/      # per-app folders for device PNGs
ROADMAP.md
README.md
LICENSE
```

---

## Roadmap

**Path:** November 2026 → mid-February 2027 readiness → May 2027 applications.

| Phase | Dates | Focus |
|-------|-------|--------|
| 1 | 10–30 Nov 2026 | Scaffolding, shared visual language, then FocusTrack |
| 2 | 1–14 Dec 2026 | Recall |
| 3 | 15 Dec 2026 – 4 Jan 2027 | FieldNotes, with holiday slack built in |
| 4 | 5–18 Jan 2027 | EdPath |
| 5 | 19 Jan – 1 Feb 2027 | SessionBoard |
| 6 | 2–15 Feb 2027 | Screenshots, demo clips, README architecture notes, visual consistency |
| 7 | 16–28 Feb 2027 | Buffer for leftover bugs or a late API change |

Full plan: **[ROADMAP.md](ROADMAP.md)**.

---

## Honest limitations

| Topic | Reality |
|-------|---------|
| **Implementation status** | FocusTrack's core app landed on 10 November 2026, with a motion and accessibility polish pass on 12 November 2026, an edit-preview, themed-loading, and week-transition pass on 16 November 2026, a theme-picker, typography-specimen, theme-motion, and habit-hero pass on 19 November 2026, a habit-reorder, swipe-to-delete undo, and tappable history pass on 23 November 2026, and a detail-delete undo and week-aligned history-grid pass on 26 November 2026. The FocusTrack phase is complete as of 30 November 2026, including distinct not-started and upcoming history-grid states and legend, plus Monday–Sunday weekday headers. Recall's core landed on 3 December 2026 (decks, cards, SM-2 review, summary, stats, and a deck deep link). A 7 December 2026 polish added undo for the last rating, resume for an in-progress sitting, undo for deck and card deletion, and a live card preview. A 10 December 2026 polish sends summary back navigation to deck detail and adds swipe-to-delete on the card list. A 14 December 2026 pass added deck search, filter, and sort, swipe-to-delete for decks, an unsaved-changes guard on the forms, and sittings that follow deck edits. The Recall phase is complete as of 14 December 2026. FieldNotes's core landed on 17 December 2026 (Drift database behind a repository, notes with tags, soft delete with undo, FTS5 full-text search, tag management, and settings). A 21 December 2026 polish added a v1 → v2 schema migration with revision counters and list indexes, Recently Deleted with restore and permanent purge, and a persisted note sort order. A 24 December 2026 polish added journal backups with restore, unsaved editor draft recovery, and a v2 → v3 schema migration adding a `note_drafts` table. A 28 December 2026 polish added persisted recent searches with a v3 → v4 schema migration, an FTS5 index rebuild under Settings → Storage, and Copy as Markdown in the note editor. A 31 December 2026 polish added local note version history with a v4 → v5 schema migration adding a `note_versions` table, and Version history in the note editor to read and restore an earlier version. The FieldNotes window stays open through 4 January 2027. EdPath and SessionBoard are not started. Screenshots still wait for the February polish pass. |
| **Visibility** | The repository is private for now and should be made public before applications. |
| **Screenshots** | Folders under [`docs/screenshots/`](docs/screenshots/) are ready; drop device PNGs during the February polish pass. |
| **Tests / CI** | FocusTrack has unit, widget, and light/dark golden tests, plus a path-filtered GitHub Actions workflow. Recall has unit and widget tests for SM-2, the review sitting (including undo, resume, and leaving the summary for the deck), validation, delete-and-restore (including swipe-to-delete on the card list), the card preview, the empty deck list, the create flow, review through summary, and the deck deep link. It has no golden tests. Its workflow is `.github/workflows/recall.yml`. FieldNotes has data tests for the Drift repository, FTS5 search, tags, revision bumps, trash purge, persisted sort preferences, v1 → v2, v2 → v3, v3 → v4, and v4 → v5 migrations on real SQLite files, note version history, recent searches, search-index rebuild, backup export and restore, invalid backup rejection, and draft storage, domain tests (including backup JSON validation and Markdown formatting), and widget tests for creating, editing, searching, filtering by tag, deleting, Recently Deleted restore and purge, a sort order that survives a restart, creating, listing, restoring, and deleting backups, invalid backup errors, draft recovery, recent searches, schema version and search-index rebuild, Copy as Markdown, version history and restoring a version, and the empty state. Its workflow is `.github/workflows/field_notes.yml`. EdPath and SessionBoard will add their own when those apps land. |

---

## License & contact

MIT — see [LICENSE](LICENSE). Code may be referenced in portfolios and interviews.

**Author:** Jian Wang
**GitHub:** [wjdartmouth](https://github.com/wjdartmouth)

---

*Initialized: 10 November 2026 · Target readiness: 15 February 2027*
