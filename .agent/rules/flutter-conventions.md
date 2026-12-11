# Flutter & Dart Conventions

> **Layer 1 (Rules — Normative).** Technical standards for writing and reviewing Dart/Flutter code in `ffxiv_crossword`.

## Environment Baseline

- **Dart SDK:** `^3.14.2` (see `pubspec.yaml`).
- **Lints:** `package:flutter_lints/flutter.yaml` via `analysis_options.yaml`.
- **Targets:** `windows`, `macos`, `web`. Avoid mobile-only assumptions (e.g., touch-only interactions); keyboard navigation is first-class for crossword input on desktop and web.

## Code Hygiene

1. **Zero Warnings:** `flutter analyze` MUST pass with zero errors and zero warnings before considering a change complete.
2. **Standard Formatting:** Format all Dart files with `dart format`.
3. **English Comments Only:** Write comments in English. Explain *why* a non-obvious constraint or invariant exists—never narrate *what* self-evident code does.
4. **Pure Logic Separation:** Keep crossword domain logic (grid representation, word placement, answer checking, clue indexing) in pure Dart free of `package:flutter/...` imports so it can be verified with fast unit tests.
5. **State Management (Occam's Razor):** Start with Flutter's built-in primitives (`StatefulWidget`, `ChangeNotifier`, `ValueNotifier`). Introduce external state-management packages only if a clear architectural bottleneck arises and is recorded in `.agent/state/decisions.md`.
6. **Immutability & Const:** Prefer `final` fields, `const` constructors, and small, focused widgets over deep build methods.

## Testing Rules

- Every pure domain module MUST have corresponding unit tests in `test/`.
- Widget tests SHOULD cover core interactive flows (e.g., selecting a cell, typing letters, switching across/down direction) rather than brittle layout details.
- Test names MUST be concise English phrases describing the expected behavior.
