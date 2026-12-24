# Domain Layer

Pure, strongly typed GDScript (`extends RefCounted`) domain models, value objects, identifiers, enums, and validation rules for **CampusVerse BD**.

## Boundary rules

- No dependencies on UI, `Node`/`SceneTree`, networking (`HTTPRequest`), database, file-system (`FileAccess`/`DirAccess`), or Android APIs.
- Campus-agnostic gameplay rules: every campus-specific entity is scoped by `CampusId` (initial campus: `bd.barishal.govt_syed_hatem_ali_college`).
- Academic GPA (`GpaCalculator` / `ExamResult`) is strictly separate from RPG XP (`Player.rpg_xp` / `Quest.rpg_xp_reward`).
- Zero third-party dependencies.

## Modules

- `core/` — `DomainError`, `ValidationResult`, `DomainEnums`, `DomainId`, `SemanticVersion`, `LocalizedText`, `WorldClock`.
- `campus/` — `CampusId`, `CampusManifestFile`, `CampusManifest` (aligned with `docs/campus-manifest.schema.json` v1), `Campus`.
- `player/` — `AvatarConfig`, `InventoryItemEntry`, `Inventory`, `Player`.
- `social/` — `Npc`, `Relationship`, `DialogueOption`, `DialogueNode`.
- `quests/` — `QuestObjective`, `Quest`.
- `academics/` — `Subject`, `TimetableSlot`, `Timetable`, `AttendanceRecord`, `ExamResult`, `GpaCalculator`.

## Running domain tests

Run the zero-dependency headless Godot 4.8 test runner from the repository root:

```bash
godot --headless --path game -s res://tests/domain/run_domain_tests.gd
```

Tests live under `game/tests/domain/`.
