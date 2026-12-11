# Maintaining `AGENT.md` and `.agent/`

> **Layer 3 (Workflows — Procedural).** Procedure for keeping agent documentation accurate, minimal, and progressively disclosed.

## Progressive Disclosure Rules

1. **Keep `AGENT.md` Lean:** Target under 100 lines. `AGENT.md` holds only project identity, non-negotiable invariants, and the index to `.agent/`. Never paste detailed guides into `AGENT.md`.
2. **One Fact, One Home:** Store each rule, architectural fact, procedure, or decision in exactly one layer. Reference it by path from other files rather than copying text.
3. **Split by Topic, Not Arbitrarily:** Keep individual files focused and scannable (target under ~150 lines). Split a file only when it accumulates distinct topics with different load triggers.
4. **Update the Index:** Whenever a file is added, renamed, or removed in `.agent/`, update the Document Index in `AGENT.md` in the same change.

## Layer Placement Checklist

Before adding or editing content, verify it belongs in the right layer:

- Is it a mandatory constraint or standard? -> `.agent/rules/`
- Is it a verified fact about the product, domain, or codebase? -> `.agent/context/`
- Is it a repeatable step-by-step procedure? -> `.agent/workflows/`
- Is it active progress, a milestone, or a recorded decision? -> `.agent/state/`

## Anti-Drift Hygiene

- Update `.agent/context/` when dependencies, platforms, or directory layouts change.
- Record non-trivial technical or game-design choices in `.agent/state/decisions.md` instead of leaving them buried in chat history.
- Remove obsolete state entries once completed or superseded (Grice's Maxim of Quantity).
