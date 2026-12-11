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
├── lib/
│   ├── main.dart                     # App entry point (FfxivCrosswordApp -> CrosswordScreen)
│   ├── domain/                       # Pure-Dart crossword domain engine (zero Flutter imports)
│   │   ├── models.dart               # Core enums, grid/puzzle models, normalization, clue numbering
│   │   ├── puzzle_validator.dart     # Schema and grid invariant verification
│   │   ├── puzzle_generator.dart     # Deterministic seedable runtime crossword generator
│   │   ├── game_session.dart         # Cell input state and submit-only answer evaluation
│   │   └── json_codec.dart           # JSON codecs for lexicon.json and daily_puzzles.json
│   └── ui/                           # Playable Flutter UI and desktop/web keyboard/IME handlers
│       ├── crossword_controller.dart # ChangeNotifier bridging GameSession and selection/input state
│       ├── crossword_grid.dart       # Interactive 2D grid with cell-anchored IME input & key handling
│       ├── clue_panel.dart           # Split/tabbed Across & Down clue lists with auto-scroll
│       ├── crossword_screen.dart     # Main screen: mode switching, clue banner, submit-only feedback
│       ├── ui_labels.dart            # Simplified Chinese user-facing enum and mode labels
│       └── sample_puzzle_source.dart # Temporary starter lexicon/daily source prior to Phase 4 assets
├── test/
│   ├── widget_test.dart              # Playable app smoke test
│   ├── domain/                       # Unit tests and fixtures for lib/domain/
│   └── ui/                           # Controller unit tests and interactive widget tests for lib/ui/
├── macos/ web/ windows/              # Target platform runners
├── analysis_options.yaml             # Dart analyzer configuration
└── pubspec.yaml                      # Package manifest
```

## Code Boundaries

Do not pre-create empty directories. Introduce boundaries under `lib/` only as corresponding code is written (per Occam's Razor):

- `lib/domain/` *(Implemented)* — Pure Dart models and rules (grid, entry, puzzle validation, deterministic generator, submit-only game session, JSON codecs). Zero Flutter UI imports.
- `lib/data/` *(Planned)* — Asset loading and bundled FFXIV puzzle/lexicon data access.
- `lib/ui/` *(Implemented)* — Flutter screens, widgets, `ChangeNotifier` controller, and desktop/web keyboard & Chinese IME handlers (FFXIV visual theming and asset integration planned in Phase 4).

## `.agent/` Four-Layer Separation of Responsibilities

| Layer | Directory | Single Responsibility | Change Cadence | Must NOT Contain |
| :--- | :--- | :--- | :--- | :--- |
| **1. Rules** | `.agent/rules/` | Mandatory constraints & standards | Rare | Project status, tutorials, architecture diagrams |
| **2. Context** | `.agent/context/` | Verified system & domain facts | Per milestone | Step-by-step SOPs, speculative unbuilt APIs |
| **3. Workflows** | `.agent/workflows/` | Repeatable task procedures | Per process change | Duplicate rule text, active task logs |
| **4. State** | `.agent/state/` | Active work, roadmap, decision log | Continuous | Coding standards, long architectural guides |
