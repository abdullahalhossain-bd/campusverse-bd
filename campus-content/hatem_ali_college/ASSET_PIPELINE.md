# Hatem Ali College — asset production brief

Status: Task 12 foundation. No real-campus model is approved or measured yet.

## Reference capture and rights

For each reference, record its stable ID and original URL/source, capture date, creator, license or written permission, allowed commercial/derivative use, view direction, building/landmark ID, and whether it is useful for geometry, material, signage, or atmosphere only.

Do not infer dimensions from a single perspective photo. Prefer measured site dimensions, authorized plans, multiple orthogonal views, or photogrammetry captured with permission. Keep private-person faces and vehicle plates out of production reference sets unless there is a clear lawful basis.

## Modeling workflow

1. Create a measured blockout in Blender using meters and a campus-local origin.
2. Match camera/view and major silhouette to approved references before adding detail.
3. Build reusable modular pieces: wall bays, columns, doors, windows, stairs, and roof sections.
4. Apply transforms, remove hidden/internal faces, merge by material where sensible, and keep UVs inside 0–1 unless documented tiling is used.
5. Use simple primitive/convex collision; avoid render-mesh collision for ordinary static buildings.
6. Create LODs only when profiling shows a benefit; use stable object IDs independent of filenames.
7. Export glTF 2.0 binary (.glb) with embedded textures and no external URI dependencies.
8. Run the validator and inspect the imported GLB in Godot before scene integration.

## Initial mobile budgets (provisional)

| Asset class | Triangle budget | Max texture dimension | GLB file budget |
|---|---:|---:|---:|
| Building | 50,000 | 2,048 | 25 MiB |
| Prop | 12,000 | 2,048 | 25 MiB |
| Vegetation | 8,000 | 2,048 | 25 MiB |
| Character | 30,000 | 2,048 | 25 MiB |
| Decoration | 8,000 | 2,048 | 25 MiB |
| Vehicle | 20,000 | 2,048 | 25 MiB |

These are conservative project gates, not universal Godot limits. Revisit them using representative target Android devices and measured frame time/memory. Prefer shared atlases/materials and instancing for repeated props/vegetation.

## Naming and folder layout

- Stable IDs use lowercase snake_case, e.g. academic_block_main or entrance_gate.
- Runtime exports live under models/<asset_id>.glb; textures are embedded for this first pipeline.
- Keep Blender source files outside runtime packages, under the source-authoring area.
- Keep reference originals and rights records separate from runtime exports.
- Runtime campus packages contain only validated data and assets, never scripts, plugins, or native libraries.

## Image-to-3D is assisted, not automatic acceptance

Use image-generation or image-to-3D tools only for a first draft/blockout. A single image cannot establish unseen geometry, dimensions, floor plan, structural details, or a building's back side. Artists must correct topology, scale, UVs, materials, collision, and provenance before export. Never use a generated reconstruction as evidence of the real campus's exact appearance.

## Current asset status

The manifest is intentionally empty until authorized references and verified source assets are collected. Do not fill it with guessed dimensions or placeholder production models.
