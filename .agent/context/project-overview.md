# Project Overview

> **Layer 2 (Context — Descriptive).** Factual overview of the product, domain, and current repository state.

## Identity

- **English Name:** FFXIV Crossword
- **Chinese Name:** 狒狒填字
- **Package Name:** `ffxiv_crossword`
- **Supported Language:** Simplified Chinese (`zh`) only.
- **Genre:** *Final Fantasy XIV*-themed crossword puzzle game.

## Current Repository State

Verified against `pubspec.yaml` and `.metadata`:

- **Status:** Pure-Dart crossword domain engine (`lib/domain/`) and playable Flutter UI (`lib/ui/`) are implemented with unit and widget tests (`test/domain/`, `test/ui/`). Currently powered by an in-memory Phase 3 starter lexicon (`SamplePuzzleSource`) until bundled JSON assets are authored in Phase 4.
- **Entry Point:** `lib/main.dart` (`FfxivCrosswordApp` hosting `CrosswordScreen`).
- **Domain Engine:** `lib/domain/` (`models.dart`, `puzzle_validator.dart`, `puzzle_generator.dart`, `game_session.dart`, `json_codec.dart`).
- **Playable UI:** `lib/ui/` (`crossword_controller.dart`, `crossword_grid.dart`, `clue_panel.dart`, `crossword_screen.dart`, `ui_labels.dart`, `sample_puzzle_source.dart`).
- **Tests:** `test/domain/` (domain unit tests), `test/ui/` (controller and interactive widget tests), and `test/widget_test.dart` (app smoke test).
- **Configured Platforms:** `windows`, `macos`, `web`.
- **Runtime Dependencies:** `flutter`, `material_ui: ^1.1.0`, `cupertino_icons: ^1.0.8`.
- **Dev Dependencies:** `flutter_test`, `flutter_lints: ^6.0.0`.

## Core Gameplay

- **Puzzle Composition:** Each puzzle selects **20 entries** from the FFXIV lexicon arranged as **10 Across** and **10 Down** words.
- **Grid Mechanics:** Across and Down entries intersect on shared characters; playable cells render as empty boxes for the player to deduce and fill in.
- **Clues:** Every entry provides a corresponding clue.
- **Verification & Hints:** Submit-only verification (no per-cell/per-word live checking); no hint or reveal mechanics.
- **Lexicon & Schema Specs:** See [`.agent/context/lexicon-spec.md`](lexicon-spec.md) for word bank rules and [`.agent/context/puzzle-schema.md`](puzzle-schema.md) for JSON schemas and grid invariants (max 25×25, single connected component).

## Game Modes & Difficulty Mixes

Every mode produces a 20-entry puzzle (10 Across, 10 Down) with a fixed `Easy : Medium : Hard` tier mix:

| Mode | Chinese UI Label | Construction | Ratio (E:M:H) | Counts (20 words) |
| :--- | :--- | :--- | :--- | :--- |
| **Daily Roulette** | `日随` | Pre-authored, one per calendar date | `5 : 3 : 2` | 10 Easy, 6 Medium, 4 Hard |
| **Hall of the Novice** | `初学者学堂` | Client-side runtime generation | `8 : 2 : 0` | 16 Easy, 4 Medium, 0 Hard |
| **Trials** | `讨伐歼灭战` | Client-side runtime generation | `6 : 3 : 1` | 12 Easy, 6 Medium, 2 Hard |
| **Raids** | `大型任务` | Client-side runtime generation | `5 : 3 : 2` | 10 Easy, 6 Medium, 4 Hard |
| **Savage** | `零式` | Client-side runtime generation | `3 : 4 : 3` | 6 Easy, 8 Medium, 6 Hard |
| **Ultimate** | `绝境战` | Client-side runtime generation | `2 : 3 : 5` | 4 Easy, 6 Medium, 10 Hard |
