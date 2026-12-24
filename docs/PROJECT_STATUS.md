# Project status and handoff

Last updated: 2026-12-24

## Completed layers
- [x] Product, architecture, roadmap and preliminary audit docs.
- [x] Godot 4.8 stable baseline recorded.
- [x] Minimal Godot project bootstrap and empty main scene.
- [x] Task 01 — Domain Layer foundation (`game/scripts/domain/`).
- [x] Task 02 — Application Layer foundation (`game/scripts/application/`).
- [x] Task 03 + Corrective Patch — Infrastructure Layer (`game/scripts/infrastructure/`).
- [x] Task 04 — Campus Content Runtime & Package Loader (`game/scripts/content_runtime/`).
- [x] Task 05 — Presentation Architecture & UI Foundation (`game/scripts/presentation/`).
- [x] Task 06 — 3D World & Environment Foundation (`game/scripts/world/`).
- [x] Task 07 — Player Controller, Third-Person Camera & Android Touch Controls (`game/scripts/gameplay/`).
- [x] Task 08 — NPC System & AI Foundation (`game/scripts/gameplay/npc/`).
- [x] Task 09 — Dialogue & Quest Runtime + Playable "First Day at College" Demo (`game/scripts/gameplay/dialogue/`, `quests/`, `demo/`).
- [x] Task 10 — College Academic Life Simulation + Playable "First Academic Day" Demo (`game/scripts/gameplay/academics/`, `game/scenes/gameplay/demo/first_academic_day_demo.tscn`, `AcademicHudOverlay`).

## Verification matrix

### Local Godot 4.8 verification (user-reported)
- [x] Domain tests: **83 passed, 0 failed**
- [x] Application tests: **36 passed, 0 failed**
- [x] Infrastructure tests: **61 passed, 0 failed**
- [x] Main scene launched successfully (`CampusVerse BD (DEBUG)`).
- [ ] Content Runtime, Presentation, World, Gameplay, NPC, Dialogue/Quest, and Academic Simulation, and Inventory & Progression tests: pending local/CI execution.

### GitHub Actions CI verification
- [x] Task 03 baseline (Run #5) passed on `250155e431d6082c8d9182245e1b91e581cb591e`.
- [ ] Task 04–10 CI run: pending push to `main`.

### Android / Device verification
- [ ] Android SDK configured and APK/AAB exported.
- [ ] Physical Android device smoke test, academic UI layout & renderer benchmark.
- [ ] PCK vs GLB + JSON package proof (ADR 0002 undecided).
- [ ] Licensed Bangla font asset review and integration.

## Next tasks
Task 11 (Inventory & Progression System) is implemented in this package with 11 headless CI test suites configured.

### Task 11 Status
- [x] Domain: `ItemDefinition`, `ItemCatalog`, `SlottedInventory`, `PlayerProgression`
- [x] Application: `PickupWorldItemUseCase`, `UseInventoryItemUseCase`
- [x] Gameplay: `WorldItemPickup`
- [x] Infrastructure: `SaveMigrator` v2 `"progression"` defaults + `SaveSerializer` helpers
- [x] Presentation: `InventoryProgressionOverlay`, `HudCompassWidget`
- [x] Tests & CI: `game/tests/gameplay/inventory/run_inventory_progression_tests.gd` (11th suite in `.github/workflows/godot-ci.yml`)
- [ ] Local Godot 4.8 / GitHub Actions runtime execution of Task 11 suite (pending local run or push to `main`).
- [ ] Task 12 has **not** been started.

### Task 11.1 — Main Playable Campus Integration
- [x] `game/scenes/main.tscn` wired to `MainCampusController` (F5 single entry point).
- [x] `Player.energy` + real `RESTORE_ENERGY` consumption wired in `UseInventoryItemUseCase`.
- [x] World pickups, Rahim NPC + Library Quest, Academic attendance, Compass, dark-slate/gold Inventory overlay, and `LocalSaveStore` save/load connected.
- [x] 12th CI suite added: `game/tests/gameplay/integration/run_main_campus_integration_tests.gd`.
- [ ] Local Godot 4.8 F5 playtest & CI run pending on Windows/GitHub.
- [ ] Task 12 has **not** been started.
