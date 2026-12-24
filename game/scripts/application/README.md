# Application Layer

Coordinates **CampusVerse BD** Domain Layer rules through repository contracts and structured use cases.

## Dependency direction

`Presentation → Application → Domain`

- Depends only on `game/scripts/domain/` models and its own `contracts/` / `results/`.
- Never depends on UI, scene nodes, `FileAccess`, `DirAccess`, `HTTPRequest`, databases, or Android APIs.
- GDScript has no native `interface` keyword; repository contracts are implemented as documented `RefCounted` base classes returning safe default values or `REPOSITORY_NOT_IMPLEMENTED` `ValidationResult` failures.

## Layout

- `contracts/`
  - `CampusRepository` — campus availability and loading.
  - `PlayerRepository` — player loading and persistence.
  - `NpcRepository` — campus-scoped NPC lookup and player relationship persistence (required by `InteractWithNpc` and `ChooseDialogue`).
  - `QuestRepository` — campus-scoped quest lookup, completion tracking, and persistence.
  - `DialogueRepository` — campus-scoped dialogue node lookup.
- `results/`
  - `UseCaseResult` — structured `{ success, errors, data }` wrapper returned by all use cases.
- `use_cases/`
  - `EnterCampusUseCase` — validates campus availability/zone and updates player state with rollback on save failure.
  - `InteractWithNpcUseCase` — enforces active-campus NPC scoping and optionally resolves an entry dialogue node.
  - `ChooseDialogueUseCase` — checks inventory/affinity preconditions, applies affinity delta with rollback on save failure, and resolves the next node.
  - `CompleteQuestUseCase` — verifies prerequisites/objectives, marks completion before awarding RPG XP once, and prevents duplicate rewards.

## Running Application tests

```bash
godot --headless --path game -s res://tests/application/run_application_tests.gd
```

Tests live under `game/tests/application/` and use in-memory fake repositories with injectable failure switches.
