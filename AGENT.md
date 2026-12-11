# AGENT.md

**Project:** FFXIV Crossword (Chinese title: 狒狒填字 | Package: `ffxiv_crossword`)  
**Stack:** Flutter (Dart `^3.14.2`) targeting `windows`, `macos`, and `web`.

## Non-Negotiable Invariants

1. **English-Only Engineering Text:** All documentation (`AGENT.md`, `.agent/**`, `README.md`) and all code comments (`//`, `///`, `TODO`) MUST be written in English. User-facing localization assets (e.g., Chinese UI labels or puzzle text) are game data, not engineering text.
2. **Grice's Cooperative Principle (Docs & Communication):**
   - *Quantity:* Provide exactly the information needed—no padding or repetition.
   - *Quality:* State only verified facts; clearly distinguish implemented state from planned design.
   - *Relation:* Stay strictly relevant to the active task.
   - *Manner:* Be concise, structured, and unambiguous.
3. **Occam's Razor (Code):** Prefer the simplest solution that satisfies current requirements. Do not introduce abstractions, dependencies, or files without a concrete present need.
4. **Progressive Disclosure:** Do not load all `.agent/` files up front. Read only the layer and document triggered by your current task.

## Four-Layer `.agent/` Architecture

`.agent/` separates responsibilities into four orthogonal layers by authority and rate of change:

| Layer | Directory | Responsibility | Load When |
| :--- | :--- | :--- | :--- |
| **1. Rules** | `.agent/rules/` | Normative constraints, principles, coding standards | Writing or reviewing code or docs |
| **2. Context** | `.agent/context/` | Descriptive project, domain, and architecture facts | Designing features or understanding the codebase |
| **3. Workflows** | `.agent/workflows/` | Procedural runbooks for recurring tasks | Running verification, shipping features, or editing docs |
| **4. State** | `.agent/state/` | Operational roadmap, active work, and decision log | Planning, resuming work, or recording decisions |

## Document Index

- **Rules (Layer 1)**
  - [`.agent/rules/principles.md`](.agent/rules/principles.md) — Language policy, Grice's Cooperative Principle, Occam's Razor.
  - [`.agent/rules/flutter-conventions.md`](.agent/rules/flutter-conventions.md) — Dart/Flutter coding, testing, and formatting rules.
- **Context (Layer 2)**
  - [`.agent/context/project-overview.md`](.agent/context/project-overview.md) — Project scope, core gameplay, and current repo state.
  - [`.agent/context/lexicon-spec.md`](.agent/context/lexicon-spec.md) — FFXIV word bank rules, difficulty tiers, and categories.
  - [`.agent/context/puzzle-schema.md`](.agent/context/puzzle-schema.md) — JSON asset schemas, grid/generator invariants, and verification rules.
  - [`.agent/context/architecture.md`](.agent/context/architecture.md) — Repository layout, module boundaries, `.agent/` layer boundaries.
- **Workflows (Layer 3)**
  - [`.agent/workflows/development.md`](.agent/workflows/development.md) — Build, format, analyze, test, and feature delivery checklist.
  - [`.agent/workflows/maintain-agent-docs.md`](.agent/workflows/maintain-agent-docs.md) — Rules for evolving `AGENT.md` and `.agent/` without bloat or drift.
- **State (Layer 4)**
  - [`.agent/state/roadmap.md`](.agent/state/roadmap.md) — Current phase, milestones, and active task status.
  - [`.agent/state/decisions.md`](.agent/state/decisions.md) — Recorded architectural and engineering decisions.
