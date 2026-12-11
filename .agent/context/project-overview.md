# Project Overview

> **Layer 2 (Context — Descriptive).** Factual overview of the product, domain, and current repository state.

## Identity

- **English Name:** FFXIV Crossword
- **Chinese Name:** 狒狒填字
- **Package Name:** `ffxiv_crossword`
- **Genre:** *Final Fantasy XIV*-themed crossword puzzle game.

## Current Repository State

Verified against `pubspec.yaml` and `.metadata`:

- **Status:** Minimal clean scaffold (default Flutter demo UI removed; renders an empty window). No game features implemented yet.
- **Entry Point:** `lib/main.dart` (`FfxivCrosswordApp` rendering an empty `Scaffold`).
- **Tests:** `test/widget_test.dart` (empty-window smoke test).
- **Configured Platforms:** `windows`, `macos`, `web`.
- **Runtime Dependencies:** `flutter`, `material_ui: ^1.1.0`, `cupertino_icons: ^1.0.8`.
- **Dev Dependencies:** `flutter_test`, `flutter_lints: ^6.0.0`.

## Domain Notes (FFXIV Crossword)

- **Subject Matter:** Clues and answers draw from *Final Fantasy XIV* (lore, jobs, characters, zones, dungeons, raids, mounts, minions, mechanics, and community terminology).
- **Core Concepts (Planned):**
  - **Grid:** 2D matrix of playable letter/character cells and blocked (black) cells.
  - **Entries / Clues:** Across and Down words anchored to numbered starting cells, each paired with an FFXIV-themed clue.
  - **Input & Navigation:** Cell selection, active direction toggle (Across/Down), keyboard and pointer input, validation/hint mechanics.
- **Language & Script Considerations (Open Design Decision):** Whether puzzles use English letters, Chinese characters (汉字), or support both has not been finalized yet. Record the decision in `.agent/state/decisions.md` before designing the puzzle schema and input handler.
