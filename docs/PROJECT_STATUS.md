# Project status and handoff

Last updated: 2026-12-24

## Repository groundwork
- [x] Product, architecture, roadmap and preliminary audit docs.
- [x] Godot 4.8 stable baseline recorded.
- [x] Minimal Godot project bootstrap and empty main scene.
- [x] Git ignore and attributes.
- [x] Android setup guide and official references.
- [x] GitHub Actions headless import/run smoke workflow + Domain & Application test steps wired.
- [x] Dependency register and package security draft.
- [x] Campus, API, validator, admin, tools and infrastructure boundaries.
- [x] Task 01 — Domain Layer foundation (`game/scripts/domain/`) and zero-dependency headless tests (`game/tests/domain/`).
- [x] Task 02 — Application Layer foundation (`game/scripts/application/`), repository contracts, 4 initial use cases, and in-memory unit tests (`game/tests/application/`).

## Not done / not claimed
- [x] CI workflow passed on GitHub Actions (Godot 4.8 headless import + main-scene smoke run; 2026-12-24, prior to Task 01/02 test steps).
- [ ] Godot 4.8 runtime execution of `run_domain_tests.gd` and `run_application_tests.gd` (Godot binary unavailable in creation sandbox; static validation only).
- [ ] Godot editor import checked locally.
- [ ] Android SDK configured.
- [ ] APK/AAB exported.
- [ ] Physical Android device smoke test.
- [ ] Compatibility vs Mobile renderer benchmark.
- [ ] PCK vs GLB + JSON package proof.
- [ ] Third-party repository integrated or Android-tested.
- [ ] CMS/API/storage selected or deployed.

## Next tasks for the game developer
1. Push Task 02 to trigger GitHub Actions and verify Domain + Application headless tests pass in Godot 4.8.
2. Open `game/` locally in Godot 4.8 stable Standard to confirm clean import.
3. Configure Android export and test a debug APK on a physical device.
4. Proceed to Task 03 (Infrastructure Layer: versioned save storage and campus package repository implementations) after Task 02 CI passes.

## Collaboration boundary
Task 02 implements only the Application Layer (`game/scripts/application/`), its unit tests (`game/tests/application/`), a surgical Domain Layer fix (`AttendanceRecord`), CI test wiring, and documentation. It intentionally does not implement Infrastructure, Presentation, player movement, camera, NPC scenes, UI, save storage, or backend services.