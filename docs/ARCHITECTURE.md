# CampusVerse BD — Architecture

## Runtime layers

1. **Presentation** — Godot scenes/UI (`game/scripts/presentation/`): menus, HUD, safe-area-aware `TouchControlsOverlay`, `DialoguePanelOverlay`, `QuestTrackerOverlay`, `AcademicHudOverlay`, and `InputIntent`. Displays state and forwards user intent; never writes saves or calls HTTP directly.
2. **Gameplay** — (`game/scripts/gameplay/`, `game/scenes/gameplay/`):
   - Core: `PlayerMovementConfig`, `ThirdPersonCameraConfig`, `PlayerInputSource`, `PlayerAnimationHook`, `PlayerController`, `ThirdPersonCameraRig`, `GameplaySession`.
   - NPC (`npc/`): `NpcRuntimeConfig`, `NpcBehaviorFsm`, `NpcScheduleEvaluator`, `NpcNavigationAdapter`, `NpcCharacter`, `NpcInteractionDetector`, `NpcSpawnManager`.
   - Dialogue (`dialogue/`): `DialogueCondition`, `DialogueAction`, `DialogueGraphValidator`, `DialogueRuntime`.
   - Quests (`quests/`): `QuestEvent`, `QuestEventBus`, `QuestRuntimeCoordinator`.
   - Academics (`academics/`): `AcademicCalendar`, `AcademicTimetableRuntime`, `ClassSessionRuntime`, `AttendanceManager`, `GradingProfile`, `ExamRuntime`, `AcademicProgression`, and `FirstAcademicDayDemoContent`/`Scene`.
   - Demo (`demo/`): `FirstDayDemoContent`, `FirstDayDemoScene`.
3. **Application** — use cases (`game/scripts/application/`): `EnterCampusUseCase`, `InteractWithNpcUseCase`, `ChooseDialogueUseCase`, and `CompleteQuestUseCase`.
4. **Domain** — rules and models (`game/scripts/domain/`): Player, Campus, NPC, Dialogue, Quest, Timetable, TimetableSlot, AttendanceRecord, Subject, ExamResult, GpaCalculator, Inventory, Relationship and WorldClock.
5. **Infrastructure** — (`game/scripts/infrastructure/`): `AtomicFileStore`, `SaveMigrator`, `SaveSerializer`, `LocalSaveStore`, `FileSystemPlayerRepository`, `FileSystemQuestRepository`, `FileSystemNpcRepository`, `FileSystemQuestCompletionTransaction`, and `InstalledCampusStore`.
6. **Content Runtime** — (`game/scripts/content_runtime/`): `CampusManifestParser`, `InstalledCampusDiscovery`, `CampusPackageLoader`, `CampusContentBundle`, `CampusLandmark`, `NpcScheduleEntry`, `InstalledCampusInfo`, `ContentCampusRepository`, and `ContentDialogueRepository`.
7. **World & Environment** — (`game/scripts/world/`, `game/scenes/world/world_root.tscn`): `WorldLightingConfig`, `WorldObjectPlacement`, `WorldEnvironmentConfig`, `WorldMaterialLibrary`, `WorldObjectFactory`, `GrayboxCampusFactory`, and `WorldRoot`.
8. **Platform Adapters** — Android file/photo picker, permissions, safe areas, vibration, audio focus and device capability adapters.

Dependency direction: Presentation → Application → Domain. Gameplay reuses Domain, Content Runtime, Application contracts, and integrates with `WorldRoot`. No circular dependencies and zero autoload singletons.

## Integrity vs. Authenticity
- **Integrity (implemented):** Byte-size and SHA-256 verification against `manifest.json`, normalized relative path checks, symlink blocking, and forbidden script/native extension blocking.
- **Authenticity (pending):** Cryptographic Ed25519 signature verification against trusted client public keys.

## Save/offline

Local saves include player/avatar configuration, campus/position, quests, relationships, attendance, GPA, inventory, achievements, settings, installed package versions, and transaction journal fields (`user://saves/save_v2.json`). GPA and RPG XP are strictly separate values.

## Task 11 — Inventory & Progression System
- **Domain:** `ItemDefinition`, `ItemCatalog` (`create_default_college_catalog()`), `SlottedInventory` (capacity/stack-aware container synced with `Inventory`), and `PlayerProgression` (deterministic `XP_PER_LEVEL = 100`, one-time reward claims, feature unlocks, strictly separate from GPA).
- **Application:** `PickupWorldItemUseCase` (with rollback on `PlayerRepository.save` failure) and `UseInventoryItemUseCase` (data-driven `RESTORE_ENERGY` / `QUEST_TRIGGER` via `QuestEventBus`; zero arbitrary script execution).
- **Gameplay:** `WorldItemPickup` (`Area3D` reusable pickup, hides only after successful pickup, prevents duplicates).
- **Infrastructure:** Backward-compatible v2 `"progression"` defaults in `SaveMigrator` plus `SaveSerializer.serialize_progression` / `deserialize_progression`.
- **Presentation:** `InventoryProgressionOverlay` (translucent dark slate glass panel, gold/amber accents, Bangla/English `LocalizedText.resolve`, Use/Split/Drop/empty/feedback states) and `HudCompassWidget` (circular top-right N/E/S/W compass badge).

## Task 11.1 — Main Playable Campus Integration
- **Entry point:** `game/scenes/main.tscn` attaches `MainCampusController` (`game/scripts/gameplay/main_campus_controller.gd`), so pressing **F5** launches one cohesive playable graybox campus.
- **Integrated systems:** `WorldRoot` + `GrayboxCampusFactory`, `GameplaySession` (player, third-person camera, touch controls), `NpcSpawnManager` (Rahim), `DialogueRuntime` + `QuestRuntimeCoordinator` (Library Quest), Academic Simulation (`AcademicCalendar`, `AcademicTimetableRuntime`, `ClassSessionRuntime`, `AttendanceManager`, `ExamRuntime`, `GradingProfile`), Task 11 Inventory & Progression (`ItemCatalog`, `SlottedInventory`, `PlayerProgression`, `WorldItemPickup`, `PickupWorldItemUseCase`, `UseInventoryItemUseCase`), `HudCompassWidget`, `InventoryProgressionOverlay`, and `LocalSaveStore` atomic persistence.
- **Energy restoration:** `Player.energy` (`0..100`) and `restore_energy` / `consume_energy` added in Domain; `UseInventoryItemUseCase` now restores energy when drinking `cha_cup` and refuses to waste it when full (`ENERGY_ALREADY_FULL`).
