# Content Runtime Layer

Offline-first, format-independent **Campus Content Runtime & Package Loader** for **CampusVerse BD**.

## Responsibilities

- **`manifest/campus_manifest_parser.gd`** — strict JSON parser and validator aligned with `docs/campus-manifest.schema.json` (v1), checking required fields, rejecting unknown fields, validating versions, rejecting duplicate normalized paths, and enforcing client compatibility.
- **`discovery/installed_campus_discovery.gd`** — scans `user://campus_packages/{active,previous}/` offline for multiple campuses, runs startup crash recovery via `InstalledCampusStore.recover_interrupted_activation()`, detects duplicate `campus_id`s, incompatible client versions, missing files, symlinks, and tampered hashes.
- **`loader/campus_package_loader.gd`** — loads validated JSON campus data into a `CampusContentBundle` (`Campus`, `CampusLandmark`, `Npc`, `NpcScheduleEntry`, `DialogueNode`, `Quest`, `Subject`, `Timetable`).
- **`repositories/content_campus_repository.gd`** & **`content_dialogue_repository.gd`** — implement Application Layer `CampusRepository` and `DialogueRepository` contracts.

## Integrity vs. Authenticity

- **Implemented (Integrity):** File size and SHA-256 verification against `manifest.json`, relative path normalization, traversal/symlink rejection, and forbidden executable/script extension blocking (`.gd`, `.gdc`, `.cs`, `.dll`, `.so`, `.wasm`, etc.).
- **NOT yet implemented (Authenticity):** Cryptographic Ed25519 signature verification against a trusted embedded public key. Do not treat manifest hash matching alone as proof of publisher authenticity.

## Package format decision (ADR 0002 — Open)

Production format (`PCK` vs `GLB + JSON`) remains undecided:

- **Godot PCK:** Fast native scene/resource mounting, but carries stricter version coupling and higher security scrutiny to guarantee zero script execution.
- **GLB + JSON:** Maximum security/auditability, format-agnostic data loading, easy cross-version compatibility and selective asset patching, with slightly more runtime assembly work.

## Running Content Runtime tests

```bash
godot --headless --path game -s res://tests/content_runtime/run_content_runtime_tests.gd
```
