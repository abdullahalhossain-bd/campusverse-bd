# Third-party dependency register

No third-party runtime dependency is approved or integrated yet.

| Candidate | Upstream | License / evidence reviewed | Status | Conditions before adoption |
|---|---|---|---|---|
| Dialogue + quest prototype | https://github.com/CodingQuests/godot-dialogue-quest-system | MIT reported in preliminary audit; README reports Godot 4.7+ | Evaluate only | Inspect source at pinned commit; test on Godot 4.8 and Android; assess save migration, event coupling and editor workflow. |
| Inventory prototype | https://github.com/CodingQuests/godot-inventory-system | MIT reported in preliminary audit; README reports Godot 4.7+ | Optional / defer | Stable item IDs; no fragile resource-path persistence; Android test; integrate only when inventory scope is defined. |
| Mobile joystick | https://github.com/Wesley-Source/versatile-mobile-joystick | MIT reported in preliminary audit; engine/Android matrix not established | Evaluate only | Test multitouch, safe areas, scaling, pause/resume and low-end Android. |
| Character controller | https://github.com/PantheraDigital/Modular-Character-Controller-for-Godot | MIT reported in preliminary audit; README lists Godot 4.4–4.6.1 | Hold | No 4.8 compatibility evidence. Prefer a small in-house controller if upgrade/testing cost is higher. |
| GDQuest third-person demo | https://github.com/gdquest-demos/godot-4-3d-third-person-controller | Code MIT; art assets CC BY-NC-SA 4.0 per preliminary license inspection | Code reference only | Do not reuse its art assets in a commercial game without separate permission/license. Review code and exact commit first. |
| Directus CMS | https://github.com/directus/directus | Preliminary package inspection only; edition/license/deployment terms not fully confirmed | Candidate only | Legal/license review, supported runtime, roles, audit, media workflow, upgrade path and hosting cost review. |

## Adoption policy

Before merging any external code:

1. Pin an exact release/tag/commit; do not depend on a moving branch.
2. Read the actual LICENSE file and asset-specific licenses.
3. Inspect source code, open issues, recent maintenance and security advisories.
4. Confirm Godot 4.8 compatibility and Android behavior with a minimal isolated test.
5. Record modifications and required attribution.
6. Add a removal/replacement plan and tests for behavior relied upon.

The preliminary audit is not a guarantee of current upstream state. Re-check every candidate at adoption time.
