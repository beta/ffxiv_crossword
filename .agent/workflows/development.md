# Development Workflow

> **Layer 3 (Workflows — Procedural).** Standard procedure for implementing and verifying changes.

## Before Writing Code

1. Read only the relevant `.agent/` docs listed in `AGENT.md` (progressive disclosure).
2. Confirm any open design questions with the user rather than guessing.
3. Choose the simplest design that fits current requirements (see `.agent/rules/principles.md`).

## Verification Commands

Run from the repository root (`ffxiv_crossword/`):

```powershell
flutter pub get
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```

If formatting fails, auto-format before re-checking:

```powershell
dart format lib test
```

## Definition of Done

- All new code comments and documentation are in English.
- No speculative abstractions or unused code introduced.
- `dart format`, `flutter analyze`, and `flutter test` pass cleanly.
- If repository structure, dependencies, or architectural decisions changed, update the matching Layer 2 (`.agent/context/`) or Layer 4 (`.agent/state/`) document in the same change.
