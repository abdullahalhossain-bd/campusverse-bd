import hashlib
import json
import struct
import tempfile
import unittest
from pathlib import Path
from tools.asset_pipeline.validate_assets import AssetValidationError, inspect_glb, validate_manifest

def make_glb():
    doc = {
        "asset": {"version": "2.0", "generator": "CampusVerse test"},
        "buffers": [{"byteLength": 42}],
        "bufferViews": [{"buffer": 0, "byteOffset": 0, "byteLength": 36},
                        {"buffer": 0, "byteOffset": 36, "byteLength": 6}],
        "accessors": [{"bufferView": 0, "componentType": 5126, "count": 3, "type": "VEC3"},
                      {"bufferView": 1, "componentType": 5123, "count": 3, "type": "SCALAR"}],
        "meshes": [{"primitives": [{"attributes": {"POSITION": 0}, "indices": 1}]}],
        "nodes": [{"mesh": 0}], "scenes": [{"nodes": [0]}], "scene": 0
    }
    chunk = json.dumps(doc, separators=(",", ":")).encode()
    chunk += b" " * ((4 - len(chunk) % 4) % 4)
    binary = bytes(44)
    total = 12 + 8 + len(chunk) + 8 + len(binary)
    return (struct.pack("<4sII", b"glTF", 2, total)
            + struct.pack("<I4s", len(chunk), b"JSON") + chunk
            + struct.pack("<I4s", len(binary), bytes((66, 73, 78, 0))) + binary)

class AssetPipelineTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        self.asset = self.root / "gate.glb"
        self.asset.write_bytes(make_glb())
        self.manifest_path = self.root / "asset_manifest.json"
        self.manifest = {
            "schema_version": 1, "campus_id": "bd.barishal.test_college",
            "assets": [{
                "id": "main_gate", "kind": "building", "file": "gate.glb",
                "sha256": hashlib.sha256(self.asset.read_bytes()).hexdigest(),
                "source": {"reference": "original blockout test fixture", "creator": "CampusVerse team",
                           "license": "CC0-1.0", "rights_status": "original"},
                "technical": {"triangles": 1, "max_texture_dimension": 0,
                              "material_count": 0, "uv_sets": 0, "lod_levels": 1, "collision": "primitive"}
            }]
        }
        self.write_manifest()

    def tearDown(self):
        self.temp.cleanup()

    def write_manifest(self):
        self.manifest_path.write_text(json.dumps(self.manifest), encoding="utf-8")

    def test_valid_glb_asset_passes(self):
        self.assertTrue(any(x.startswith("OK main_gate") for x in validate_manifest(self.manifest_path, self.root)))

    def test_hash_mismatch_fails(self):
        self.manifest["assets"][0]["sha256"] = "0" * 64
        self.write_manifest()
        with self.assertRaisesRegex(AssetValidationError, "SHA-256 mismatch"):
            validate_manifest(self.manifest_path, self.root)

    def test_path_traversal_fails(self):
        self.manifest["assets"][0]["file"] = "../gate.glb"
        self.write_manifest()
        with self.assertRaisesRegex(AssetValidationError, "unsafe asset path"):
            validate_manifest(self.manifest_path, self.root)

    def test_pending_rights_fail_by_default(self):
        self.manifest["assets"][0]["source"]["rights_status"] = "pending"
        self.write_manifest()
        with self.assertRaisesRegex(AssetValidationError, "rights status is pending"):
            validate_manifest(self.manifest_path, self.root)

    def test_triangle_budget_fails(self):
        self.manifest["assets"][0]["technical"]["triangles"] = 50001
        self.write_manifest()
        with self.assertRaisesRegex(AssetValidationError, "triangle budget exceeded"):
            validate_manifest(self.manifest_path, self.root)

    def test_triangle_count_must_match_glb(self):
        self.manifest["assets"][0]["technical"]["triangles"] = 2
        self.write_manifest()
        with self.assertRaisesRegex(AssetValidationError, "manifest triangles 2 does not match"):
            validate_manifest(self.manifest_path, self.root)

    def test_empty_manifest_is_valid_scaffold(self):
        self.manifest["assets"] = []
        self.write_manifest()
        self.assertTrue(any(x.startswith("WARN:") for x in validate_manifest(self.manifest_path, self.root)))

    def test_malformed_field_types_fail_cleanly(self):
        self.manifest["assets"][0]["kind"] = []
        self.write_manifest()
        with self.assertRaisesRegex(AssetValidationError, "kind is unsupported"):
            validate_manifest(self.manifest_path, self.root)
        self.manifest["assets"][0]["kind"] = "building"
        self.manifest["assets"][0]["file"] = []
        self.write_manifest()
        with self.assertRaisesRegex(AssetValidationError, "file must be a string"):
            validate_manifest(self.manifest_path, self.root)

    def test_embedded_png_dimensions_and_materials_are_measured(self):
        png = bytes.fromhex("89504e470d0a1a0a") + struct.pack(">I", 13) + b"IHDR" + struct.pack(">II", 4, 2) + bytes(5)
        png += struct.pack(">I", 0) + b"IEND"
        doc = {"asset": {"version": "2.0"}, "buffers": [{"byteLength": len(png)}],
               "bufferViews": [{"buffer": 0, "byteOffset": 0, "byteLength": len(png)}],
               "images": [{"bufferView": 0, "mimeType": "image/png"}],
               "materials": [{"name": "brick"}]}
        measured = inspect_glb(doc, png, "texture.glb")
        self.assertEqual(measured["max_texture_dimension"], 4)
        self.assertEqual(measured["material_count"], 1)

    def test_uv_bounds_outside_unit_square_fail(self):
        doc = {"accessors": [{"count": 3, "min": [0, 0], "max": [1.2, 1]}],
               "meshes": [{"primitives": [{"attributes": {"POSITION": 0, "TEXCOORD_0": 0}}]}]}
        with self.assertRaisesRegex(AssetValidationError, "UV bounds exceed"):
            inspect_glb(doc, b"", "uv.glb")

if __name__ == "__main__":
    unittest.main()
