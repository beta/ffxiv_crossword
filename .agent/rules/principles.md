# Engineering & Communication Principles

> **Layer 1 (Rules — Normative).** Mandatory standards governing language, documentation, communication, and code design.

## 1. Language Policy

- **English Only for Engineering Artifacts:** Every documentation file (`AGENT.md`, `.agent/**`, `README.md`, changelogs) and every code comment (`//`, `///`, `TODO`, `FIXME`) MUST be written in English.
- **Identifiers:** All Dart symbols, file names, test descriptions, and commit messages MUST use English.
- **Game Content Exception:** In-game localized strings (such as Chinese puzzle clues, answers, or UI copy for *狒狒填字*) belong strictly in data/localization files, never in code comments or engineering docs.
- **User Conversation:** Match the user's preferred language in chat while keeping all written project files in English.

## 2. Grice's Cooperative Principle (Docs & Communication)

Apply all four Gricean maxims when authoring documentation or communicating with collaborators:

| Maxim | Rule | Practice |
| :--- | :--- | :--- |
| **Quantity** | Be as informative as required, and no more. | Omit filler, throat-clearing, and restated facts. Link to canonical docs instead of duplicating content. |
| **Quality** | Do not state what is false or unsupported. | Verify file paths, commands, and dependencies before citing them. Label planned items explicitly as *planned* rather than *implemented*. |
| **Relation** | Be relevant. | Keep each document scoped to its layer and topic; keep responses focused on the user's actual question or goal. |
| **Manner** | Be perspicuous (clear, brief, orderly). | Prefer short sentences, bullet points, and tables over dense prose. Avoid ambiguous pronouns and vague qualifiers. |

## 3. Occam's Razor (Code & Architecture)

*"Entities must not be multiplied beyond necessity."*

- **Simplest Working Solution:** Solve today's concrete requirement with the least complexity that remains clear and testable.
- **No Speculative Generality:** Do not create abstract base classes, service locators, plugin registries, or wrapper layers for a single implementation. Introduce an abstraction only when a second concrete use case or an explicit test boundary requires it.
- **Minimal Dependencies:** Rely on the Dart SDK and Flutter standard libraries first. Add a `pub.dev` package only when it eliminates significant non-trivial effort and carries acceptable maintenance cost.
- **Small, Flat Structure:** Avoid deep folder hierarchies and single-file boilerplate splits until file size or domain boundaries justify them.
- **Delete, Don't Comment Out:** Remove dead code, unused template scaffolding, and obsolete helpers immediately.
