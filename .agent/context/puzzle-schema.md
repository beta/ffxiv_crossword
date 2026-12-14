# Puzzle & Lexicon Data Schema

> **Layer 2 (Context — Descriptive).** JSON asset formats, domain invariants, and verification rules for `ffxiv_crossword`.

## Asset Layout

Bundled as Flutter assets under `assets/` (registered in `pubspec.yaml`):

- `assets/lexicon.json` — Master Simplified Chinese (`zh`) FFXIV word bank used by the runtime puzzle generator.
- `assets/daily_puzzles.json` — Pre-authored date-keyed puzzles for Daily Roulette (`日随`).

## Lexicon Schema (`assets/lexicon.json`)

```json
{
  "version": 1,
  "entries": [
    {
      "id": "loc_limsa_lominsa",
      "answer": "<normalized_zh_answer>",
      "clue": "<zh_clue>",
      "category": "regions_locations",
      "difficulty": "easy",
      "tags": ["利姆萨罗敏萨", "拉诺西亚", "黑涡团"]
    }
  ]
}
```

| Field | Type | Constraints |
| :--- | :--- | :--- |
| `id` | `string` | Unique stable ASCII identifier. |
| `answer` | `string` | Official Simplified Chinese name; 2–15 chars; punctuation & whitespace stripped (see `.agent/context/lexicon-spec.md`). |
| `clue` | `string` | Non-empty Simplified Chinese clue. |
| `category` | `string` | One of the 21 canonical category keys below. |
| `difficulty` | `string` | `"easy"`, `"medium"`, or `"hard"`. |
| `tags` | `string[]` | Up to 5 unique, non-empty, trimmed Simplified Chinese keyword tags describing the entry's thematic associations (reused across related entries). |

### Canonical Category Keys (21)

`regions_locations`, `npc_names`, `jobs_classes`, `actions_skills`, `duties_pvp`, `boss_names`, `gameplay_systems`, `factions_organizations`, `races_allied_societies`, `lore_the_twelve`, `mounts_minions`, `seasonal_events`, `currencies_items`, `statuses_mechanics`, `housing`, `equipment_glamour`, `quests_chronicles`, `crafting_gathering`, `social_community`, `gold_saucer`, `behind_the_scenes`.

## Daily Puzzles Schema (`assets/daily_puzzles.json`)

Pre-authored puzzles reference lexicon entries by `id` and resolve `answer`, `clue`, `category`, and `difficulty` from `assets/lexicon.json` at decode time.

```json
{
  "version": 1,
  "puzzles": [
    {
      "date": "2026-12-11",
      "width": 15,
      "height": 15,
      "entries": [
        {
          "number": 1,
          "direction": "across",
          "row": 0,
          "col": 2,
          "id": "loc_limsa_lominsa"
        }
      ]
    }
  ]
}
```

| Field | Type | Constraints |
| :--- | :--- | :--- |
| `date` | `string` | Unique ISO calendar date (`YYYY-MM-DD`). |
| `width`, `height` | `int` | Tight bounding-box dimensions; `1 <= width <= 25`, `1 <= height <= 25`. |
| `entries` | `array` | Exactly 20 placed entries: 10 `"across"` and 10 `"down"`. |
| `entries[].number` | `int` | 1-based clue number assigned in row-major order by unique start `(row, col)`. |
| `entries[].direction` | `string` | `"across"` or `"down"`. |
| `entries[].row`, `col` | `int` | 0-based start coordinates within grid bounds. |
| `entries[].id` | `string` | Lexicon entry ID referencing `assets/lexicon.json`. |

## Grid & Generator Invariants

Applies identically to pre-authored Daily Roulette puzzles and runtime-generated random puzzles:

1. **Composition:** Exactly 20 distinct answers (10 Across, 10 Down) matching the mode's `Easy:Medium:Hard` counts in `.agent/context/project-overview.md`.
2. **Bounds:** Normalized tight bounding box with `width <= 25` and `height <= 25` (origin shifted so minimum occupied row and column are `0`).
3. **Bounded Connectivity (Max 2 Components, Min 4 Entries Each):** All 20 entries must form at most 2 connected components through shared intersection cells, and each connected component must contain at least 4 entries.
4. **Intersection Validity:** Overlapping Across and Down entries must have the identical character at every shared cell.
5. **No Unintended Adjacency:**
   - The cells immediately before an entry's start and after its end along its direction must be empty or out-of-bounds.
   - Two parallel entries must not touch orthogonally unless every touching cell belongs to a valid perpendicular entry.
6. **Clue Numbering:** Starting coordinates are numbered sequentially from `1` in top-to-bottom, left-to-right order; Across and Down entries sharing a start cell share one number.

## Verification & Hint Rules

- **Submit-Only Verification:** No per-cell or per-word correctness feedback while editing. The domain engine evaluates player input only upon explicit submission.
- **No Hints:** No reveal-letter, reveal-word, or auto-hint mechanics.
