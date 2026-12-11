# Roadmap & Active State

> **Layer 4 (State — Operational).** Current project phase, planned milestones, and active work.

## Current Phase

**Phase 0 — Project Bootstrap** (Active)

- Flutter project initialized (`windows`, `macos`, `web`).
- `AGENT.md` and four-layer `.agent/` documentation established.

## Planned Milestones (Draft — Pending Design Confirmation)

| Phase | Milestone | Status |
| :--- | :--- | :--- |
| 0 | Project bootstrap & `.agent/` documentation setup | Done |
| 1 | Game design & puzzle data schema (language/script, grid rules, clue format) | Pending |
| 2 | Core crossword domain engine & unit tests (`lib/domain/`) | Pending |
| 3 | Playable Flutter UI & desktop/web keyboard navigation (`lib/ui/`) | Pending |
| 4 | FFXIV puzzle content, theming, and polish (`lib/data/`, `lib/ui/`) | Pending |

## Open Questions for Next Step

1. **Puzzle Script / Language:** Will puzzles use Chinese characters (汉字), English letters, or support both?
2. **Grid Style:** Classic symmetric crossword (dense interlocking cells) or Chinese-style fill-in / sparse intersection grid (填字格)?
3. **Puzzle Source:** Hand-authored bundled JSON puzzles, procedural generator, or both?
