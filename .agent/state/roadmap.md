# Roadmap & Active State

> **Layer 4 (State — Operational).** Current project phase, planned milestones, and active work.

## Current Phase

**Phase 2 — Core Crossword Domain Engine & Unit Tests (`lib/domain/`)** (Pending Start)

- Phase 0 (bootstrap & `.agent/` setup) and Phase 1 (game design, lexicon spec, JSON schema, and generator invariants) are complete.
- Specifications live in `.agent/context/project-overview.md`, `.agent/context/lexicon-spec.md`, and `.agent/context/puzzle-schema.md`.

## Planned Milestones

| Phase | Milestone | Status |
| :--- | :--- | :--- |
| 0 | Project bootstrap, template cleanup & `.agent/` setup | Done |
| 1 | Game design, lexicon categories & puzzle data schema | Done |
| 2 | Core crossword domain engine & unit tests (`lib/domain/`) | Pending |
| 3 | Playable Flutter UI & desktop/web keyboard navigation (`lib/ui/`) | Pending |
| 4 | FFXIV puzzle content, theming, and polish (`lib/data/`, `lib/ui/`) | Pending |

## Phase 2 Implementation Checklist

1. **Domain Models (`lib/domain/`):** Pure Dart models for lexicon entries, difficulty modes, placed entries, grids, and game state (zero Flutter imports).
2. **Puzzle Validator:** Verify all invariants in `.agent/context/puzzle-schema.md` (20 entries, 10A/10D, difficulty counts, ≤25×25 bounds, single connected component, intersection/adjacency rules, clue numbering).
3. **Runtime Crossword Generator:** Deterministic (seedable) generator producing valid 20-entry connected grids within 25×25 from a lexicon for any random difficulty mode.
4. **Game Session & Submit-Only Checker:** Cell input state management and final submission evaluation.
5. **JSON Serialization & Unit Tests (`test/domain/`):** Parse/serialize `lexicon.json` and `daily_puzzles.json` schemas, with comprehensive unit tests covering validator edge cases, generator reliability, and submission checking.
