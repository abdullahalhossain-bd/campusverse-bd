# Infrastructure Layer

Concrete local persistence, serialization, schema migration, recoverable storage, and campus package storage boundary for **CampusVerse BD**.

## Dependency direction

`Infrastructure → Application contracts + Domain models`

- Never moves domain rules into storage classes.
- Never writes save or package data into `res://` (always uses `user://` or isolated test paths).
- No third-party dependencies, networking, CMS SDKs, or UI dependencies.

## Modules

- `storage/atomic_file_store.gd` — temp-file write (`.tmp`), read-back verification, backup rotation (`.bak.1`, `.bak.2`), rename promotion, and injectable failure stages for testing.
- `migrations/save_migrator.gd` — versioned save schema pipeline (`CURRENT_SCHEMA_VERSION = 2`, migrates `v1 → v2`, rejects unsupported future versions).
- `serialization/save_serializer.gd` — explicit JSON-safe `Dictionary` serialization for Domain models (`Player`, `AvatarConfig`, `Inventory`, `Quest`, `Relationship`, `AttendanceRecord`, `ExamResult`, `LocalizedText`). Keeps academic GPA strictly separate from RPG XP.
- `persistence/local_save_store.gd` — coordinates `SaveMigrator` + `AtomicFileStore`, missing-save handling, corrupted primary detection, and backup recovery.
- `persistence/file_system_player_repository.gd` — implements `PlayerRepository` with in-memory rollback on write failure.
- `persistence/file_system_quest_repository.gd` — implements `QuestRepository` (including `unmark_completed`) with rollback on write failure.
- `persistence/file_system_npc_repository.gd` — implements `NpcRepository`, separating NPC content definitions from persisted relationship state.
- `campus_content/installed_campus_store.gd` — format-agnostic campus package staging, path traversal rejection, forbidden extension rejection, byte-size and SHA-256 verification, and rollback preserving the last known-good installed package.

## Unresolved package-format decision (ADR 0002)

Production campus packages have **not** yet selected Godot `PCK` versus data-driven `GLB + JSON`. `InstalledCampusStore` intentionally abstracts directory boundaries and validation without locking either format or executing downloaded scripts.

## Running Infrastructure tests

```bash
godot --headless --path game -s res://tests/infrastructure/run_infrastructure_tests.gd
```
