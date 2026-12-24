# Project status and handoff

Last updated: 2026-12-24

## Repository groundwork
- [x] Product, architecture, roadmap and preliminary audit docs.
- [x] Godot 4.8 stable baseline recorded.
- [x] Minimal Godot project bootstrap and empty main scene.
- [x] Git ignore and attributes.
- [x] Android setup guide and official references.
- [x] GitHub Actions headless import/run smoke workflow.
- [x] Dependency register and package security draft.
- [x] Campus, API, validator, admin, tools and infrastructure boundaries.
- [x] Task 01 — Domain Layer foundation (`game/scripts/domain/`) and zero-dependency headless tests (`game/tests/domain/`).

## Not done / not claimed
- [x] CI workflow passed on GitHub Actions (Godot 4.8 headless import + main-scene smoke run; 2026-12-24).
- [ ] Godot 4.8 runtime execution of `game/tests/domain/run_domain_tests.gd` (Godot binary unavailable in creation sandbox; static validation only).
- [ ] Godot editor import checked locally.
- [ ] Android SDK configured.
- [ ] APK/AAB exported.
- [ ] Physical Android device smoke test.
- [ ] Compatibility vs Mobile renderer benchmark.
- [ ] PCK vs GLB + JSON package proof.
- [ ] Third-party repository integrated or Android-tested.
- [ ] CMS/API/storage selected or deployed.

## Next tasks for the game developer
1. Install Godot 4.8 stable Standard, open `game/`, and run `godot --headless --path game -s res://tests/domain/run_domain_tests.gd`.
2. Confirm the empty main scene opens and runs.
3. Configure Android export and test a debug APK on a physical device.
4. Proceed to Task 02 (Application Layer interfaces and core use cases) after reviewing Task 01.
5. Keep the first campus graybox separate from production campus assets.

## Collaboration boundary
Task 01 implements only the pure Domain Layer (`game/scripts/domain/`) and its tests (`game/tests/domain/`). It intentionally does not implement Application, Infrastructure, Presentation, player movement, NPC scenes, dialogue UI, save system, or backend services.