# World & Environment Foundation

Modular, Android-first **3D World & Environment Foundation** for **CampusVerse BD**.

## Structure

- `config/world_lighting_config.gd` — daylight defaults and `low_end_mobile_preset()` (directional shadows off).
- `config/world_object_placement.gd` — transform/size/collision metadata separated from mesh generation.
- `config/world_environment_config.gd` — validated environment configuration reusing Domain `CampusId`.
- `builders/world_material_library.gd` — shared `StandardMaterial3D` pool minimizing state changes.
- `builders/world_object_factory.gd` — primitive mesh builders with selective `StaticBody3D` collision.
- `builders/graybox_campus_factory.gd` — generic placeholder campus layout (NOT a detailed real-campus recreation).
- `runtime/world_root.gd` — reusable `Node3D` root managing `IDLE → INITIALIZING → READY / ERROR → DISPOSED` lifecycle and safe re-initialization.

## Boundaries

- Zero UI, presentation controller, persistence, player movement, camera-follow, or NPC dependencies.
- Zero `_process()` per-frame overhead.

## Running World tests

```bash
godot --headless --path game -s res://tests/world/run_world_tests.gd
```
