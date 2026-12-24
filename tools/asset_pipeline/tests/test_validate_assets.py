import hashlib
import json
import struct
import tempfile
import unittest
from pathlib import Path
from tools.asset_pipeline.validate_assets import AssetValidationError, validate_manifest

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
            + struct.pack("<I4s", len(binary), b"BIN\x00") + binary)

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
                "technical": {"triangles": 1, "max_texture_dimension": 1024,
                              "lod_levels": 1, "collision": "primitive"}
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
        with self.assertRaisesRegex(AssetValidationError, "does not match GLB count"):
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

if __name__ == "__main__":
    unittest.main()
