# CampusVerse BD — Development Roadmap

## Phase 0 — Repository and feasibility
- [x] Pin initial prototype baseline to Godot 4.8 stable; validate Android export and patch compatibility on device.
- Configure CI smoke build and code formatting/static checks.
- Audit dependencies, licenses, maintenance and compatibility.
- **Exit:** reproducible Android build and approved dependency register.

## Phase 1 — Core playable prototype
- Third-person CharacterBody3D movement, camera, collision and touch controls.
- Graybox campus test area.
- **Exit:** movement/interaction works on physical Android devices.

## Phase 2 — Hatem Ali College vertical slice
- Collect authorized references and record provenance.
- Model recognizable gate, academic building, outdoor route and one classroom.
- Add navigation, lighting and mobile optimization.
- **Exit:** one representative campus loop runs on target devices.

## Phase 3 — Player and NPC
- Custom avatar configuration and core animations.
- Fictional teachers/students, navigation, schedules and interaction.
- **Exit:** NPC interaction and player state survive save/load.

## Phase 4 — Dialogue, comedy and quests
- Branching dialogue, conditions, outcomes, quest journal and event cooldowns.
- **Exit:** complete one college-day story sequence without broken state.

## Phase 5 — Academic gameplay
- Timetable, attendance, subject activities, assignment and one exam/GPA flow.
- **Exit:** complete one study mission and examination.

## Phase 6 — Save and offline
- Versioned saves, migration, backup recovery and offline startup.
- **Exit:** restart game/device offline and continue with installed campus.

## Phase 7 — Admin and campus delivery
- CMS roles, game API, object storage, package builder and validator.
- Publish and download a second test campus without a new APK.
- **Exit:** end-to-end author → validate → review → publish → download → verify → load.

## Task 12 — Campus Asset Pipeline
- [x] Define reference provenance, rights, Blender-to-GLB workflow and provisional mobile budgets.
- [x] Add versioned campus asset manifest schema and dependency-free GLB validator.
- [x] Add automated validator tests and CI job.
- [ ] Add embedded texture dimension/material/UV inspection.
- [ ] Add Blender batch export checks, LOD/collision workflow and Godot import smoke tests.
- [ ] Profile representative assets on target Android devices and tune budgets.
- **Exit:** one rights-cleared Hatem Ali campus asset moves reproducibly from Blender source to validated GLB and loads efficiently in Godot on Android.

## Phase 8 — Production hardening
- Device matrix, performance profiling, crash/error handling, localization QA, security review and release pipeline.
- **Exit:** release checklist passes.

## First vertical slice
Build only: player movement + one recognizable campus zone + one NPC + one dialogue + one quest + save/load. Do not build every system simultaneously.

## Quality gates
- Every feature has a documented owning layer and interface.
- Automated tests pass; Android-specific behavior is tested on real devices.
- Loading, empty, offline, error and recovery states are implemented.
- No third-party dependency is approved without license and compatibility review.
- No campus package can execute downloaded code.
