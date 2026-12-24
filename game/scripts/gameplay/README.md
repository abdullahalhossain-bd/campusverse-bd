# Gameplay Layer — Player Controller & Third-Person Camera

Reusable, Android-first **Player Controller & Third-Person Camera** module for **CampusVerse BD**.

## Structure

- `config/player_movement_config.gd` — validated speeds, acceleration, deceleration, gravity, slope, and capsule settings.
- `config/third_person_camera_config.gd` — validated follow distance, height, smoothing, sensitivities, pitch limits, and collision margin.
- `input/player_input_source.gd` — device-independent adapter producing Task 05 `InputIntent` instances (touch, keyboard/mouse, gamepad).
- `animation/player_animation_hook.gd` — minimal `IDLE / WALK / RUN` state hook decoupled from licensed character assets.
- `player/player_controller.gd` — `CharacterBody3D` controller with deterministic step math, gravity/floor/slope handling, placeholder visual, and clean lifecycle.
- `camera/third_person_camera_rig.gd` — smooth orbit camera with clamped pitch and reused `PhysicsRayQueryParameters3D` collision avoidance.
- `runtime/gameplay_session.gd` — integrates a Task 06 `WorldRoot` with player, camera, input source, and generic safe spawn resolution.

## Input Flow

```
TouchControlsOverlay (Presentation) ─┐
Keyboard / Mouse (Desktop)          ─┼─▶ PlayerInputSource ─▶ InputIntent (Task 05) ─▶ PlayerController
Gamepad (Controller)                ─┘
```

## Boundaries

- Reuses Task 05 `InputIntent` without duplicating it.
- Contains zero filesystem, persistence, HTTP, UI, NPC, dialogue, or quest dependencies.
- Contains zero hardcoded campus coordinates; safe spawn checks use `WorldEnvironmentConfig` placements generically.
- No global autoload singletons and no third-party dependencies.

## Running Gameplay tests

```bash
godot --headless --path game -s res://tests/gameplay/run_gameplay_tests.gd
```

## Known Limitations

- Placeholder capsule visual is used until licensed character models and animations are ready.
- On-device Android touch ergonomics, FPS, and camera collision feel still require hardware verification.
