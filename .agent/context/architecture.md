# Architecture

> **Layer 2 (Context — Descriptive).** Current repository structure, intended module boundaries, and `.agent/` layer design.

## Current Repository Layout

```text
ffxiv_crossword/
├── AGENT.md                  # Always-on entry point and progressive disclosure router
├── .agent/                   # Four-layer agent documentation
│   ├── rules/                # Layer 1: Normative rules and coding standards
│   ├── context/              # Layer 2: Descriptive project and architecture docs
│   ├── workflows/            # Layer 3: Procedural engineering runbooks
│   └── state/                # Layer 4: Operational roadmap and decision log
├── assets/                   # Bundled Simplified Chinese FFXIV game data and fonts (registered in pubspec.yaml)
│   ├── fonts/                # Subsetted MiSans Regular & Bold TTF fonts
│   ├── lexicon.json          # Master FFXIV word bank (595 entries across all 14 categories)
│   └── daily_puzzles.json    # Pre-authored date-keyed Daily Roulette puzzles
├── lib/
│   ├── main.dart                     # App entry point (FfxivCrosswordApp, theme toggle -> CrosswordScreen)
│   ├── domain/                       # Pure-Dart crossword domain engine (zero Flutter imports)
│   │   ├── models.dart               # Core enums, grid/puzzle models, normalization, clue numbering
│   │   ├── puzzle_validator.dart     # Schema and grid invariant verification
│   │   ├── puzzle_generator.dart     # Deterministic seedable runtime crossword generator
│   │   ├── game_session.dart         # Cell input state and submit-only answer evaluation
│   │   ├── daily_progress.dart       # Daily Roulette completion history and consecutive streak rules
│   │   └── json_codec.dart           # JSON codecs for lexicon.json and daily_puzzles.json
│   ├── data/                         # Bundled JSON asset loading and persistent local progress
│   │   ├── puzzle_repository.dart    # AssetBundle loader, in-memory cache, daily date lookup, random generation
│   │   └── daily_progress_repository.dart # SharedPreferences persistence for Daily Roulette completions
│   └── ui/                           # Playable Flutter UI, FFXIV theming, and keyboard/IME handlers
│       ├── ffxiv_theme.dart          # Light/dark ThemeData and FfxivCrosswordColors extension
│       ├── crossword_controller.dart # ChangeNotifier bridging GameSession and selection/input state
│       ├── crossword_grid.dart       # Interactive 2D grid with cell-anchored IME input & key handling
│       ├── clue_panel.dart           # Split/tabbed Across & Down clue lists with difficulty tags & auto-scroll
│       ├── crossword_screen.dart     # Main screen: responsive top bar, mode switcher, clue banner, submit & victory UI
│       └── ui_labels.dart            # Simplified Chinese user-facing enum and mode labels
├── test/
│   ├── widget_test.dart              # Playable app smoke test (loads bundled assets)
│   ├── domain/                       # Unit tests and fixtures for lib/domain/
│   ├── data/                         # Bundled asset invariant and PuzzleRepository tests
│   └── ui/                           # Controller unit tests and interactive widget tests for lib/ui/
├── tool/
│   ├── gb2312_chars.txt      # Preserved GB2312 Level-1 + Level-2 baseline Simplified Chinese character set (6,763 chars)
│   ├── common_zh_chars.txt   # Generated union of gb2312_chars.txt plus all CJK ideographs from lexicon, puzzles, and UI
│   └── subset_fonts.dart     # Rebuilds common_zh_chars.txt and subsets MiSans fonts using Flutter SDK font-subset
├── macos/ web/ windows/              # Target platform runners
├── analysis_options.yaml             # Dart analyzer configuration
└── pubspec.yaml                      # Package manifest
```

## Code Boundaries

Do not pre-create empty directories. Introduce boundaries under `lib/` only as corresponding code is written (per Occam's Razor):

- `lib/domain/` *(Implemented)* — Pure Dart models and rules (grid, entry, puzzle validation, deterministic generator, submit-only game session, daily completion/streak logic, JSON codecs). Zero Flutter UI imports.
- `lib/data/` *(Implemented)* — Asset loading, in-memory caching, bundled FFXIV puzzle/lexicon access (`PuzzleRepository`), and `shared_preferences` persistence for Daily Roulette completions (`DailyProgressRepository`).
- `lib/ui/` *(Implemented)* — Flutter screens, FFXIV light/dark themes, widgets, `ChangeNotifier` controller, and desktop/web keyboard & Chinese IME handlers.

## `.agent/` Four-Layer Separation of Responsibilities

| Layer | Directory | Single Responsibility | Change Cadence | Must NOT Contain |
| :--- | :--- | :--- | :--- | :--- |
| **1. Rules** | `.agent/rules/` | Mandatory constraints & standards | Rare | Project status, tutorials, architecture diagrams |
| **2. Context** | `.agent/context/` | Verified system & domain facts | Per milestone | Step-by-step SOPs, speculative unbuilt APIs |
| **3. Workflows** | `.agent/workflows/` | Repeatable task procedures | Per process change | Duplicate rule text, active task logs |
| **4. State** | `.agent/state/` | Active work, roadmap, decision log | Continuous | Coding standards, long architectural guides |
