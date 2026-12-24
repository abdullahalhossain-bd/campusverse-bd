# Project status and handoff

Last updated: 2026-12-24

## Repository groundwork
- [x] Product, architecture, roadmap and preliminary audit docs.
- [x] Godot 4.8 stable baseline recorded.
- [x] Minimal Godot project bootstrap and empty main scene.
- [x] Git ignore and attributes.
- [x] Android setup guide and official references.
- [x] GitHub Actions workflow configured for import, main-scene smoke run, Domain, Application, and Infrastructure tests.
- [x] Dependency register and package security draft.
- [x] Campus, API, validator, admin, tools and infrastructure boundaries.
- [x] Task 01 — Domain Layer foundation (`game/scripts/domain/`) and tests (`game/tests/domain/`).
- [x] Task 02 — Application Layer foundation (`game/scripts/application/`), repository contracts, 4 initial use cases, and tests (`game/tests/application/`).
- [x] Task 03 — Infrastructure Layer foundation (`game/scripts/infrastructure/`), Task 02 rollback fixes (`CompleteQuestUseCase`, `ChooseDialogueUseCase`), versioned save system, `InstalledCampusStore`, and tests (`game/tests/infrastructure/`).

## CI verification vs. local / device verification
- [x] **Bootstrap CI (prior to Task 01/02/03):** GitHub Actions headless import + main-scene smoke run passed on 2026-12-24.
- [ ] **Task 01–03 CI execution:** `run_domain_tests.gd`, `run_application_tests.gd`, and `run_infrastructure_tests.gd` NOT yet executed in this sandbox (Godot 4.8 binary unavailable here). Push to GitHub to run them on Actions.
- [ ] Godot 4.8 editor import checked locally.
- [ ] Android SDK configured and APK/AAB exported.
- [ ] Physical Android device smoke test (incl. real filesystem rename/recovery behavior).
- [ ] Compatibility vs Mobile renderer benchmark.
- [ ] PCK vs GLB + JSON package proof (ADR 0002 undecided).
- [ ] Third-party repository integrated or Android-tested.
- [ ] CMS/API/storage selected or deployed.

## Next tasks for the game developer
1. Push Task 03 to `main` and confirm all 5 GitHub Actions steps pass on Godot 4.8 stable.
2. Open `game/` locally in Godot 4.8 stable Standard to verify clean import.
3. Proceed to Task 04 (Content Runtime / local campus package data loader & schema validation) after CI passes.

## Collaboration boundary
Task 03 implements only Infrastructure local persistence, save migrations, repository implementations, campus package storage boundary, Task 02 rollback fixes, CI test steps, and docs. It intentionally does not implement Presentation/UI, player movement, camera, NPC AI, remote APIs, CMS, or final PCK/GLB format lock.