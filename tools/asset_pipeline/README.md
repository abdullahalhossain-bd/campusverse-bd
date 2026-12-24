# CampusVerse BD asset pipeline (Task 12)

The pipeline validates campus GLB assets without third-party Python packages.

## Validate a campus

From the repository root:

~~~powershell
python tools/asset_pipeline/validate_assets.py --manifest campus-content/hatem_ali_college/asset_manifest.json
python -m unittest discover -s tools/asset_pipeline/tests -v
~~~

The manifest directory is the default asset root. Model paths are relative to that root.

## Manifest contract

Each asset records a stable ID, kind, relative GLB path and SHA-256; source reference, creator, license and rights status; triangle count, measured maximum embedded texture dimension, material count, UV-set count, LOD count and collision strategy.

The validator checks safe paths and symlinks, file size, SHA-256, GLB 2.0 structure, embedded-only buffers/images, measured triangle count, PNG/JPEG texture dimensions, material count, UV-set count and UV bounds when accessor min/max metadata is present. UVs outside 0..1 fail and need authoring review. Per-kind triangle budgets and provenance are enforced. Pending rights fail unless --allow-pending-rights is used for local review; that override is not release approval.

Textures must be embedded PNG/JPEG images. External image/buffer references are rejected. Textures larger than 2048px are rejected. Models with no textures declare max_texture_dimension as 0.

No third-party Python package is required. Python 3.10+ is recommended.

## Scope and limitations

This increment inspects image dimensions and basic material/UV metadata. It does not perform visual texture/UV quality review, validate shader complexity, generate LODs/colliders, sign packages, or benchmark Android runtime performance. UV bounds are checked only when the GLB accessor contains min/max metadata; Blender export should preserve accessor bounds. Godot import and visual review remain required.

See campus-content/hatem_ali_college/ASSET_PIPELINE.md for Blender conventions and provisional mobile budgets.


## Blender batch export helper

The Blender-side helper exports selected mesh objects to one GLB and writes a JSON technical report. It checks stable asset ID syntax, metric meter units, applied positive scale, triangle budget, UV bounds, material/texture metadata and texture dimensions before export.

Example from PowerShell at the repository root (adjust the Blender executable and source file):

~~~powershell
& "C:\Program Files\Blender Foundation\Blender 4.3\blender.exe" --background "authoring\hatem_ali_college.blend" --python tools/asset_pipeline/blender_export.py -- --asset-id academic_block_main --kind building --output campus-content/hatem_ali_college/models/academic_block_main.glb --report campus-content/hatem_ali_college/models/academic_block_main.report.json
~~~

The helper does not invent rights metadata, generate LODs or collision geometry, or replace visual review. Add the report's technical values and SHA-256 to the campus manifest, attach the verified source/rights record, then run the dependency-free GLB validator. Blender must have its glTF 2.0 exporter enabled.
