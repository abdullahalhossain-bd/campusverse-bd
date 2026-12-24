# Content pipeline tools

The Task 12 asset pipeline lives in tools/asset_pipeline.

- GLB asset manifest schema and dependency-free validator are implemented.
- Unit tests cover valid GLB, hash mismatch, path traversal, pending rights, triangle budgets, triangle-count mismatch, and the empty-campus scaffold.
- CI runs the validator tests and validates the Hatem Ali campus manifest.

Planned follow-up tooling:
- inspect embedded texture dimensions and material/UV budgets;
- Blender batch export and deterministic naming checks;
- LOD/collision generation and GLB import smoke tests;
- asset inventory reports and reproducible package builder;
- package signing/verification (owned by the later security/package-delivery tasks).

Keep tools reproducible and document exact tool versions. Do not put runtime gameplay logic here.
