# CampusVerse BD — Architecture

## Runtime layers

1. **Presentation** — Godot scenes/UI: menus, HUD, touch controls, dialogue, quest journal. Displays state and forwards user intent; never writes saves or calls HTTP directly.
2. **Application** — use cases (`game/scripts/application/`): `EnterCampusUseCase`, `InteractWithNpcUseCase`, `ChooseDialogueUseCase`, and `CompleteQuestUseCase`. Coordinates domain operations through `RefCounted` repository contracts (`CampusRepository`, `PlayerRepository`, `NpcRepository`, `QuestRepository`, `DialogueRepository`) and returns structured `UseCaseResult` objects.
3. **Domain** — rules and models (`game/scripts/domain/`): Player, Campus, NPC, Dialogue, Quest, Timetable, Attendance, Subject, Exam, GPA, Inventory, Relationship and WorldClock. Must not depend on UI, HTTP, CMS SDKs or Android APIs.
4. **Infrastructure** — (`game/scripts/infrastructure/`): `AtomicFileStore`, `SaveMigrator` (v1→v2), `SaveSerializer`, `LocalSaveStore`, `FileSystemPlayerRepository`, `FileSystemQuestRepository`, `FileSystemNpcRepository`, and `InstalledCampusStore`. Implements Application contracts using `user://` only, with temp-file writes, backup rotation, corruption recovery, and staged package activation.
5. **Content Runtime** — validates manifests/data, resolves assets, loads campus scenes, spawns NPCs and schedules.
6. **Platform Adapters** — Android file/photo picker, permissions, safe areas, vibration, audio focus and device capability adapters.

Dependency direction: Presentation → Application → Domain. Application depends on repository contracts (`RefCounted` base classes in `game/scripts/application/contracts/`); Infrastructure and Content Runtime implement them. Platform Adapters implement application-facing interfaces. No circular dependencies.

## Cloud layers

7. **Admin/CMS** — campus editors, asset upload, roles, preview, review and publish workflow. Directus is a candidate, not yet approved.
8. **Game API** — published catalog, compatibility checks, package metadata, short-lived signed download URLs, rate limiting and authorization.
9. **Data/Asset Delivery** — PostgreSQL metadata plus immutable package objects in S3-compatible storage/CDN.

## Publish and download flow

Admin drafts campus → uploads assets → automated validation → preview → reviewer approval → immutable version published → client fetches catalog → downloads to temporary storage → verifies manifest signature and file hashes → validates compatibility → atomically installs → loads offline.

## Campus package security

- Packages contain data/assets only. Never execute downloaded GDScript or native code.
- Manifest includes campus ID, package version, schema version, minimum client version, entry scene, file list, sizes and hashes.
- Reject path traversal, unexpected file types, oversized assets, missing references and unsupported schemas.
- Preserve last known-good package until new package has passed validation and load smoke test.
- Use HTTPS and short-lived signed URLs.

## Package format decision

Do not choose PCK blindly. Prototype PCK runtime loading on Android with the pinned Godot version and compare it with a data-driven GLB + JSON package. Record results in an ADR before production use.

## Save/offline

Local saves include player/avatar configuration, campus/position, quests, relationships, attendance, GPA, inventory, achievements, settings and installed package versions. Use versioned schemas, migrations, temp-file writes with read-back verification, backup rotation and corruption recovery (`user://saves/save_v2.json`). No source avatar photo is stored by default. Installed campus content remains playable offline.

## Key module boundaries

- player: movement, camera, input, interaction
- avatar: customization and appearance
- npc: navigation, schedules and state
- dialogue: branching conversations and validated outcomes
- comedy_events: contextual events and cooldowns
- quests: objectives, prerequisites and rewards
- academics/examinations: attendance, subjects, exams and GPA
- relationships: NPC relationship state
- campus_runtime: scene loading, spawn points and area transitions
- content_delivery: catalog, download, verification and cache
- save_system: persistence and migration
- localization: Bangla/English strings

GPA and RPG XP are separate values. Campus-specific content must be data-driven; shared gameplay rules must not contain hard-coded campus assumptions.
