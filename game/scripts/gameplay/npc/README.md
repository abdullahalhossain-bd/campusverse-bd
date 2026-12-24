# NPC System & AI Foundation

Modular, Android-first **NPC System & AI Foundation** under `game/scripts/gameplay/npc/`.

## Structure

- `config/npc_runtime_config.gd` — wraps Domain `Npc` entity with spawn, speed, capsule, wander, decision-interval, interaction, and zone mapping settings.
- `ai/npc_behavior_fsm.gd` — deterministic FSM (`IDLE`, `WANDER`, `SCHEDULED_MOVE`, `GO_TO_LOCATION`, `RETURN_TO_IDLE`) with explicit transition rules and decision throttling.
- `schedule/npc_schedule_evaluator.gd` — evaluates Task 04 `NpcScheduleEntry` windows against an injected Domain `WorldClock` with deterministic overlap tie-breaking.
- `navigation/npc_navigation_adapter.gd` — destination validation, repath throttling, and stuck detection compatible with `NavigationRegion3D` / `NavigationAgent3D`.
- `character/npc_character.gd` — reusable `CharacterBody3D` NPC actor with pooled visual support, optional `NavigationAgent3D`, and `IDLE / WALK` animation hook.
- `interaction/npc_interaction_detector.gd` — nearest interactable NPC detection and start/end signals for Task 09 dialogue integration.
- `spawning/npc_spawn_manager.gd` — spawns NPCs against a ready `WorldRoot`, prevents duplicate IDs, enforces `max_active_npcs`, resolves safe spawns, pools mesh/material, and cleans up safely.

## Navigation Setup Strategy

Because Task 06's graybox world builds geometry procedurally at runtime without a pre-baked `NavigationMesh`, `NpcSpawnManager` accepts an optional `NavigationRegion3D` reference. When a campus scene ships with a baked `NavigationMesh` inside a `NavigationRegion3D`, pass that node to `NpcSpawnManager.initialize(world_root, max_npcs, nav_region)`. When navigation is absent, `NpcCharacter` validates destinations against world bounds/solid placements and degrades cleanly without crashing or rebuilding meshes every frame.

## Boundaries

- Reuses Domain `Npc`, Domain `WorldClock`, and Content Runtime `NpcScheduleEntry`.
- Zero dialogue trees, quest state, rewards, academic timetable/attendance, UI, filesystem, or HTTP dependencies.
- Zero hardcoded real-campus NPC identities.

## Running NPC tests

```bash
godot --headless --path game -s res://tests/gameplay/npc/run_npc_tests.gd
```

## Known Limitations

- Graybox world does not yet ship a pre-baked `NavigationMesh`.
- On-device Android profiling with full NPC counts and distance-based tick throttling tuning remain pending hardware testing.
- Placeholder capsule meshes are used until licensed character assets are available.
