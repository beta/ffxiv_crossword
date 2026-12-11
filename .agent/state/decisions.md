# Decision Log

> **Layer 4 (State — Operational).** Concise record of settled project, engineering, and design decisions.

| ID | Date | Decision | Rationale |
| :--- | :--- | :--- | :--- |
| **D-001** | 2026-12-11 | Use `AGENT.md` as an always-on router paired with a four-layer `.agent/` layout (`rules`, `context`, `workflows`, `state`). | Enforces progressive disclosure and separates normative, descriptive, procedural, and operational concerns cleanly. |
| **D-002** | 2026-12-11 | Require English for all project documentation and code comments; restrict non-English text to game data / localization assets. | Keeps codebase and agent context consistent and unambiguous while still supporting localized FFXIV game content. |
| **D-003** | 2026-12-11 | Apply Grice's Cooperative Principle to documentation/communication and Occam's Razor to code. | Maximizes signal-to-noise ratio in docs and prevents over-engineering in code. |
