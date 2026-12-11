# Decision Log

> **Layer 4 (State — Operational).** Concise record of settled project, engineering, and design decisions.

| ID | Date | Decision | Rationale |
| :--- | :--- | :--- | :--- |
| **D-001** | 2026-12-11 | Use `AGENT.md` as an always-on router paired with a four-layer `.agent/` layout (`rules`, `context`, `workflows`, `state`). | Enforces progressive disclosure and separates normative, descriptive, procedural, and operational concerns cleanly. |
| **D-002** | 2026-12-11 | Require English for all project documentation and code comments; restrict non-English text to game data / localization assets. | Keeps codebase and agent context consistent and unambiguous while still supporting localized FFXIV game content. |
| **D-003** | 2026-12-11 | Apply Grice's Cooperative Principle to documentation/communication and Occam's Razor to code. | Maximizes signal-to-noise ratio in docs and prevents over-engineering in code. |
| **D-004** | 2026-12-11 | *(Superseded by D-007)* Support both Chinese (`zh`) and English (`en`) gameplay and lexicons. | Aligns with the bilingual product identity (狒狒填字 / FFXIV Crossword). |
| **D-005** | 2026-12-11 | Use 20-entry puzzles (10 Across, 10 Down) drawn from a 2–15 character punctuation-stripped lexicon with Easy/Medium/Hard tiers. | Establishes consistent puzzle density, grid sizing bounds, and difficulty calibration across terms. |
| **D-006** | 2026-12-11 | Expand lexicon to 14 categories and restrict all entries (including combat statuses/mechanics) to official in-game names only, excluding community slang. | Broadens vocabulary variety and intersection density while keeping answers canonical and unambiguous. |
| **D-007** | 2026-12-11 | Scope gameplay and lexicon to Simplified Chinese (`zh`) only (supersedes D-004). | Eliminates bilingual lexicon overhead and English multi-word spacing issues; engineering docs and code comments remain English-only per D-002. |
| **D-008** | 2026-12-11 | Support both client-side runtime random puzzle generation and pre-authored date-keyed daily puzzles (Daily Roulette / `日随`). | Provides unlimited replayability alongside a curated shared daily challenge. |
| **D-009** | 2026-12-11 | Use fixed Easy:Medium:Hard tier mixes for 20-entry puzzles: Daily Roulette (`5:3:2`) and five random-mode presets—Hall of the Novice (`8:2:0`), Trials (`6:3:1`), Raids (`5:3:2`), Savage (`3:4:3`), and Ultimate (`2:3:5`). | Maps cleanly to exact integer word counts in a 20-entry grid and mirrors iconic FFXIV duty progression. |
| **D-010** | 2026-12-11 | Enforce a maximum 25×25 grid size and require all 20 entries to form a single connected component. | Guarantees readable desktop/web grid proportions while preserving genuine crossword deduction across intersections. |
| **D-011** | 2026-12-11 | Store lexicon and pre-authored daily puzzles as bundled JSON files under `assets/`. | Keeps game data decoupled from Dart source and simplifies authoring, validation, and daily updates. |
| **D-012** | 2026-12-11 | Evaluate answers only on final submission and omit all hint/reveal mechanics. | Keeps gameplay pure and eliminates mid-puzzle feedback complexity from the domain engine and UI. |
| **D-013** | 2026-12-11 | Capture Simplified Chinese IME commits via a single invisible `TextField` anchored to the selected grid cell, suspending hardware shortcut interception while IME composition is active. | Enables native multi-character Hanzi IME input and nearby candidate popups on Windows, macOS, and Web without breaking arrow, Space, Tab, or Backspace navigation. |
