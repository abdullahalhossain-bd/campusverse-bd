#!/usr/bin/env python3
"""Deterministic Blender selection-to-GLB export and technical report helper.

Run from a Blender background process:
blender --background campus_source.blend --python tools/asset_pipeline/blender_export.py -- \
  --asset-id academic_block_main --kind building --output campus-content/hatem_ali_college/models/academic_block_main.glb \
  --report campus-content/hatem_ali_college/models/academic_block_main.report.json
"""
from __future__ import annotations
import argparse, hashlib, json, math, sys
from pathlib import Path
import bpy

TRIANGLE_BUDGETS = {"building": 50000, "prop": 12000, "vegetation": 8000,
                    "character": 30000, "decoration": 8000, "vehicle": 20000}
MAX_TEXTURE_DIMENSION = 2048
MAX_LOD_LEVELS = 3
EPSILON = 1e-5

def parse_args():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--asset-id", required=True)
    parser.add_argument("--kind", choices=sorted(TRIANGLE_BUDGETS), required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--report", type=Path, required=True)
    parser.add_argument("--lod-levels", type=int, default=0)
    parser.add_argument("--collision", choices=("none", "primitive", "convex"), default="primitive")
    parser.add_argument("--allow-uv-tiling", action="store_true")
    return parser.parse_args(argv)

def fail(message: str):
    raise RuntimeError(message)

def collect_selected_meshes():
    objects = sorted((obj for obj in bpy.context.selected_objects if obj.type == "MESH"),
                     key=lambda obj: obj.name_full)
    if not objects:
        fail("Select at least one mesh object before exporting.")
    if len({obj.name_full for obj in objects}) != len(objects):
        fail("Selected mesh object names must be unique.")
    return objects

def inspect_selection(objects, allow_uv_tiling: bool):
    depsgraph = bpy.context.evaluated_depsgraph_get()
    triangles, materials, uv_sets, max_texture, texture_names = 0, set(), 0, 0, set()
    for obj in objects:
        if any(not math.isfinite(value) for value in obj.scale):
            fail(f"{obj.name}: non-finite object scale.")
        if any(value <= 0 for value in obj.scale):
            fail(f"{obj.name}: zero or negative scale; fix transforms before export.")
        if any(abs(value - 1.0) > EPSILON for value in obj.scale):
            fail(f"{obj.name}: scale is not applied. Use Ctrl+A > Scale in Blender.")
        evaluated = obj.evaluated_get(depsgraph)
        mesh = evaluated.to_mesh(preserve_all_data_layers=True, depsgraph=depsgraph)
        try:
            mesh.calc_loop_triangles()
            triangles += len(mesh.loop_triangles)
            uv_sets = max(uv_sets, len(mesh.uv_layers))
            for layer in mesh.uv_layers:
                for item in layer.data:
                    uv = item.uv
                    if not allow_uv_tiling and (uv.x < -EPSILON or uv.y < -EPSILON
                            or uv.x > 1.0 + EPSILON or uv.y > 1.0 + EPSILON):
                        fail(f"{obj.name}: UV coordinates exceed 0..1 in {layer.name}.")
            for slot in obj.material_slots:
                if slot.material:
                    materials.add(slot.material.name)
        finally:
            evaluated.to_mesh_clear()
    for material in bpy.data.materials:
        if material.name not in materials or not material.use_nodes or not material.node_tree:
            continue
        for node in material.node_tree.nodes:
            if node.type != "TEX_IMAGE" or not node.image:
                continue
            image = node.image
            if image.source == "TILED":
                fail(f"{image.name}: UDIM/tiled textures are not supported.")
            if image.source not in {"FILE", "GENERATED"}:
                fail(f"{material.name}: unsupported image source for {image.name}.")
            width, height = image.size
            if width <= 0 or height <= 0:
                fail(f"{image.name}: image dimensions unavailable; reload or pack it.")
            max_texture = max(max_texture, width, height)
            texture_names.add(image.name)
    return {"triangles": triangles, "max_texture_dimension": max_texture,
            "material_count": len(materials), "uv_sets": uv_sets,
            "texture_images": sorted(texture_names), "objects": [obj.name_full for obj in objects]}

def main():
    args = parse_args()
    if not (2 <= len(args.asset_id) <= 64) or any(
        char not in "abcdefghijklmnopqrstuvwxyz0123456789_-" for char in args.asset_id):
        fail("asset-id must be a lowercase stable identifier.")
    if not 0 <= args.lod_levels <= MAX_LOD_LEVELS:
        fail(f"lod-levels must be 0..{MAX_LOD_LEVELS}.")
    units = bpy.context.scene.unit_settings
    if units.system != "METRIC" or abs(units.scale_length - 1.0) > EPSILON:
        fail("Set Blender scene units to Metric with Unit Scale = 1.0 (meters).")
    objects = collect_selected_meshes()
    stats = inspect_selection(objects, args.allow_uv_tiling)
    budget = TRIANGLE_BUDGETS[args.kind]
    if stats["triangles"] <= 0:
        fail("Selection contains no triangle geometry.")
    if stats["triangles"] > budget:
        fail(f"Triangle budget exceeded: {stats['triangles']} > {budget}.")
    if stats["max_texture_dimension"] > MAX_TEXTURE_DIMENSION:
        fail(f"Texture dimension exceeds {MAX_TEXTURE_DIMENSION}px.")
    output, report_path = args.output.resolve(), args.report.resolve()
    output.parent.mkdir(parents=True, exist_ok=True)
    report_path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    result = bpy.ops.export_scene.gltf(
        filepath=str(output), export_format="GLB", use_selection=True,
        export_apply=True, export_yup=True, export_materials="EXPORT",
        export_image_format="AUTO", export_cameras=False, export_lights=False,
        export_animations=False)
    if "FINISHED" not in result or not output.is_file():
        fail("Blender glTF exporter did not produce the requested GLB.")
    report = {
        "report_schema": 1, "asset_id": args.asset_id, "kind": args.kind,
        "file": output.name, "sha256": hashlib.sha256(output.read_bytes()).hexdigest(),
        "file_bytes": output.stat().st_size,
        "technical": {"triangles": stats["triangles"],
            "max_texture_dimension": stats["max_texture_dimension"],
            "material_count": stats["material_count"], "uv_sets": stats["uv_sets"],
            "lod_levels": args.lod_levels, "collision": args.collision},
        "authoring": {"blender_version": bpy.app.version_string,
            "source_blend": bpy.data.filepath, "objects": stats["objects"],
            "texture_images": stats["texture_images"], "uv_tiling_allowed": args.allow_uv_tiling},
        "note": "Review provenance/rights manually and run validate_assets.py before registration."
    }
    report_path.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(report, indent=2))

if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(f"BLENDER ASSET EXPORT FAILED: {exc}", file=sys.stderr)
        raise
