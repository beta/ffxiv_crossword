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
│   └── main.dart             # App entry point (minimal empty window)
├── test/
│   └── widget_test.dart      # Empty-window smoke test
├── macos/ web/ windows/      # Target platform runners
├── analysis_options.yaml     # Dart analyzer configuration
└── pubspec.yaml              # Package manifest
```

## Guiding Code Boundaries (Planned)

Do not pre-create empty directories. Introduce these boundaries under `lib/` only as corresponding code is written (per Occam's Razor):

- `lib/domain/` — Pure Dart models and rules (grid, cell, entry, puzzle validation, solver state). Zero Flutter UI imports.
- `lib/data/` — Puzzle loading, serialization, and bundled FFXIV puzzle assets/definitions.
- `lib/ui/` — Flutter screens, widgets, theming, and keyboard/pointer interaction handlers.

## `.agent/` Four-Layer Separation of Responsibilities

| Layer | Directory | Single Responsibility | Change Cadence | Must NOT Contain |
| :--- | :--- | :--- | :--- | :--- |
| **1. Rules** | `.agent/rules/` | Mandatory constraints & standards | Rare | Project status, tutorials, architecture diagrams |
| **2. Context** | `.agent/context/` | Verified system & domain facts | Per milestone | Step-by-step SOPs, speculative unbuilt APIs |
| **3. Workflows** | `.agent/workflows/` | Repeatable task procedures | Per process change | Duplicate rule text, active task logs |
| **4. State** | `.agent/state/` | Active work, roadmap, decision log | Continuous | Coding standards, long architectural guides |
