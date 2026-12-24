# Preliminary Repository Audit

Audit date: 2026-12-24. This is a source/README/license inspection only; no candidate has been integrated or Android-tested in this project.

| Candidate | Inspection result | Current decision |
|---|---|---|
| CodingQuests/godot-dialogue-quest-system | README states Godot 4.7+, tested on 4.7.2 Windows, Compatibility renderer, GDScript-only, branching dialogue/conditions/effects/quest objectives/editor. MIT license inspected. | Prototype candidate; adapt to our domain/events and test Android/save migration. |
| CodingQuests/godot-inventory-system | README states Godot 4.7+, Compatibility renderer, data/UI separation, stack logic and save/load. MIT license inspected. Resource-path saves may break if resources are renamed. | Optional candidate; stable item IDs and own migration required. |
| Wesley-Source/versatile-mobile-joystick | README describes fixed/dynamic joystick and input zones; MIT license inspected. Android matrix/version not established. | Prototype candidate; test multitouch, safe areas and lifecycle. |
| PantheraDigital/Modular-Character-Controller-for-Godot | README v3.0.1 lists Godot 4.4, 4.5 and 4.6.1; MIT license inspected. No 4.7 compatibility claim observed. | Hold pending isolated Godot 4.7 + Android test. Otherwise implement small CharacterBody3D controller. |
| gdquest-demos/godot-4-3d-third-person-controller | LICENSE: source code MIT; 3D art assets CC BY-NC-SA 4.0. | Do not use its art assets in a commercial game without separate rights. Code only after review. |
| Directus | Repository package.json inspected: Node 26 and pnpm 12 engine requirements. License/edition terms not confirmed in this audit. | CMS candidate only; verify licensing, hosting, roles and extensions before selection. |

Links:
- https://github.com/CodingQuests/godot-dialogue-quest-system
- https://github.com/CodingQuests/godot-inventory-system
- https://github.com/Wesley-Source/versatile-mobile-joystick
- https://github.com/PantheraDigital/Modular-Character-Controller-for-Godot
- https://github.com/gdquest-demos/godot-4-3d-third-person-controller
- https://github.com/directus/directus

## Decisions still open
- Exact Godot patch version and renderer.
- PCK versus GLB + JSON campus package.
- Final CMS and game API hosting.
- Minimum Android OS/device/RAM/GPU requirements.
- Rights and provenance for campus references and signage.

## Rule
Candidates are not production dependencies until license, source, maintenance, compatibility and Android behavior are checked. Never copy a repository wholesale without review.
