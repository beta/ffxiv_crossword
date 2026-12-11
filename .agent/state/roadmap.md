# Roadmap & Active State

> **Layer 4 (State — Operational).** Current project phase, planned milestones, and active work.

## Current Phase

**Phase 4 — FFXIV Puzzle Content, Theming, and Polish (`lib/data/`, `lib/ui/`)** (Complete)

- All planned milestones (Phases 0–4) are implemented and verified: pure-Dart domain engine (`lib/domain/`), bundled FFXIV Simplified Chinese lexicon (`assets/lexicon.json`) and pre-authored daily puzzles (`assets/daily_puzzles.json`), asset repository (`lib/data/`), playable desktop/web Flutter UI with Chinese IME support and FFXIV light/dark theming (`lib/ui/`), and full unit/asset/widget test coverage (`test/`).
- Specifications live in `.agent/context/project-overview.md`, `.agent/context/lexicon-spec.md`, and `.agent/context/puzzle-schema.md`.

## Planned Milestones

| Phase | Milestone | Status |
| :--- | :--- | :--- |
| 0 | Project bootstrap, template cleanup & `.agent/` setup | Done |
| 1 | Game design, lexicon categories & puzzle data schema | Done |
| 2 | Core crossword domain engine & unit tests (`lib/domain/`) | Done |
| 3 | Playable Flutter UI & desktop/web keyboard navigation (`lib/ui/`) | Done |
| 4 | FFXIV puzzle content, theming, and polish (`lib/data/`, `lib/ui/`) | Done |
