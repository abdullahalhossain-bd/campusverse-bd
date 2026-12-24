# CampusVerse BD asset pipeline (Task 12)

The first deliverable is a dependency-free validator for campus GLB assets.

## Validate a campus

From the repository root, run:

~~~powershell
python tools/asset_pipeline/validate_assets.py --manifest campus-content/hatem_ali_college/asset_manifest.json
python -m unittest discover -s tools/asset_pipeline/tests -v
~~~

The manifest directory is the default asset root. Model paths are relative to that root.

## Manifest contract

Each asset records a stable ID, kind, relative GLB path and SHA-256; source reference, creator, license and rights status; triangle count, maximum texture dimension, LOD count and collision strategy.

The validator checks path traversal and symlinks, file size, SHA-256, GLB 2.0 container structure, embedded-only buffer/image references, measured triangle count from mesh accessors, per-kind triangle budgets and required provenance. Assets with pending rights fail unless --allow-pending-rights is used for local review. That override is not release approval.

No third-party Python package is required. Python 3.10+ is recommended.

## Scope and limitations

This first increment does not yet inspect texture dimensions from embedded image bytes, validate UV coverage/material count, generate LODs, or benchmark Android runtime performance. Manifest texture dimensions are declared metadata until image-byte inspection is implemented. It also does not sign or publish campus packages; package authenticity and delivery belong to later security/backend tasks.

See campus-content/hatem_ali_college/ASSET_PIPELINE.md for Blender conventions and provisional mobile budgets.
