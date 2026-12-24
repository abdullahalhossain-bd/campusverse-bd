# Development workflow

## Daily workflow

1. Pull the latest `main` before starting.
2. Open only the `game/` project in Godot.
3. Make one small change with a clear owning layer.
4. Run the project and the relevant tests locally.
5. Check the Git diff; do not commit generated imports, exports, secrets or unrelated asset churn.
6. Update architecture/ADR docs when a boundary or technical decision changes.
7. Commit with a focused message.

## Before adding a dependency

Record its repository URL, exact tag/commit, license, maintenance status, Godot compatibility, Android evidence, modifications and removal plan in `docs/DEPENDENCIES.md`. A README claim is not an Android compatibility test.

## Content changes

- Keep campus-specific dialogue, schedules, quest definitions and configuration data out of shared gameplay rules.
- Record campus reference provenance and rights.
- Validate manifests and package assets before review/publish.
- Never execute downloaded campus scripts.

## Validation checklist

- [ ] Godot editor opens the project without parse/import errors.
- [ ] Main scene runs.
- [ ] No generated files or secrets are staged.
- [ ] Relevant automated tests pass.
- [ ] Android debug export installs and launches on a physical device.
- [ ] Offline launch and pause/resume are checked when relevant.
- [ ] Documentation and dependency register are updated.
