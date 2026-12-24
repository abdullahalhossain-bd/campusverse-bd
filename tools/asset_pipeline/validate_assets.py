#!/usr/bin/env python3
"""Dependency-free validator for CampusVerse campus GLB asset manifests."""
from __future__ import annotations
import argparse, base64, hashlib, json, re, struct, sys
from pathlib import Path, PurePosixPath
from typing import Any

SCHEMA_VERSION = 1
MAX_FILE_BYTES = 25 * 1024 * 1024
MAX_TEXTURE_DIMENSION = 2048
MAX_LOD_LEVELS = 3
TRIANGLE_BUDGETS = {"building": 50000, "prop": 12000, "vegetation": 8000, "character": 30000, "decoration": 8000, "vehicle": 20000}
ALLOWED_COLLISION = {"none", "primitive", "convex"}

class AssetValidationError(Exception):
    pass

def require(condition: bool, message: str) -> None:
    if not condition:
        raise AssetValidationError(message)

def safe_asset_path(root: Path, relative: Any) -> Path:
    require(isinstance(relative, str) and bool(relative.strip()), "file must be a non-empty relative path")
    require("\\" not in relative, f"asset path must use forward slashes: {relative!r}")
    rel = PurePosixPath(relative)
    require(not rel.is_absolute() and ".." not in rel.parts, f"unsafe asset path: {relative!r}")
    require(rel.suffix.lower() == ".glb", f"runtime model must be a .glb file: {relative!r}")
    base = root.resolve()
    candidate = base.joinpath(*rel.parts)
    require(candidate.exists() and candidate.is_file(), f"asset file does not exist: {relative}")
    require(not candidate.is_symlink(), f"symbolic links are not allowed: {relative}")
    resolved = candidate.resolve()
    require(resolved == base or base in resolved.parents, f"asset escapes asset root: {relative}")
    return resolved

def read_glb(path: Path) -> tuple[dict[str, Any], bytes]:
    data = path.read_bytes()
    require(len(data) >= 20, f"{path.name}: GLB is too small")
    magic, version, declared = struct.unpack_from("<4sII", data, 0)
    require(magic == b"glTF", f"{path.name}: invalid GLB magic")
    require(version == 2, f"{path.name}: only GLB 2.0 is supported")
    require(declared == len(data), f"{path.name}: GLB length header does not match file size")
    offset, index, document, binary = 12, 0, None, b""
    while offset < len(data):
        require(offset + 8 <= len(data), f"{path.name}: truncated GLB chunk header")
        length, kind = struct.unpack_from("<I4s", data, offset)
        offset += 8
        require(length % 4 == 0, f"{path.name}: GLB chunk is not 4-byte aligned")
        require(offset + length <= len(data), f"{path.name}: GLB chunk exceeds file length")
        chunk = data[offset:offset + length]
        offset += length
        if index == 0:
            require(kind == b"JSON", f"{path.name}: first GLB chunk must be JSON")
        if kind == b"JSON":
            require(document is None, f"{path.name}: duplicate JSON chunks")
            try:
                document = json.loads(chunk.decode("utf-8").rstrip(" \t\r\n\x00"))
            except (UnicodeDecodeError, json.JSONDecodeError) as exc:
                raise AssetValidationError(f"{path.name}: invalid GLB JSON: {exc}") from exc
        elif kind == b"BIN\x00":
            require(not binary, f"{path.name}: duplicate BIN chunks")
            binary = chunk
        index += 1
    require(offset == len(data) and isinstance(document, dict), f"{path.name}: missing or malformed GLB JSON chunk")
    require(isinstance(document.get("asset"), dict) and document["asset"].get("version") == "2.0",
            f"{path.name}: glTF asset.version must be '2.0'")
    for group in ("buffers", "images"):
        entries = document.get(group, [])
        require(isinstance(entries, list), f"{path.name}: {group} must be an array")
        for item in entries:
            require(isinstance(item, dict), f"{path.name}: malformed {group} entry")
            uri = item.get("uri")
            require(uri is None or (isinstance(uri, str) and uri.startswith("data:")),
                    f"{path.name}: external {group} URI is forbidden")
    return document, binary

def embedded_image_bytes(image: dict[str, Any], doc: dict[str, Any], binary: bytes, filename: str) -> bytes:
    if "bufferView" in image:
        views = doc.get("bufferViews", [])
        index = image["bufferView"]
        require(isinstance(index, int) and 0 <= index < len(views), f"{filename}: image has invalid bufferView")
        view = views[index]
        require(isinstance(view, dict), f"{filename}: malformed image bufferView")
        offset, length = view.get("byteOffset", 0), view.get("byteLength")
        require(isinstance(offset, int) and isinstance(length, int) and offset >= 0 and length > 0
                and offset + length <= len(binary), f"{filename}: image bufferView is outside embedded BIN data")
        return binary[offset:offset + length]
    uri = image.get("uri")
    require(isinstance(uri, str) and uri.startswith("data:"), f"{filename}: image must be embedded")
    try:
        header, payload = uri.split(",", 1)
        require(";base64" in header, f"{filename}: embedded image must use base64 data URI")
        return base64.b64decode(payload, validate=True)
    except (ValueError, base64.binascii.Error) as exc:
        raise AssetValidationError(f"{filename}: invalid embedded image data URI") from exc

def image_dimensions(data: bytes, filename: str) -> tuple[int, int]:
    if data.startswith(b"\x89PNG\r\n\x1a\n"):
        require(len(data) >= 24 and data[12:16] == b"IHDR", f"{filename}: malformed PNG image")
        width, height = struct.unpack_from(">II", data, 16)
    elif data.startswith(b"\xff\xd8"):
        width = height = 0
        pos = 2
        while pos + 4 <= len(data):
            if data[pos] != 0xFF:
                pos += 1
                continue
            while pos < len(data) and data[pos] == 0xFF:
                pos += 1
            if pos >= len(data):
                break
            marker = data[pos]
            pos += 1
            if marker in (0xD8, 0xD9) or 0xD0 <= marker <= 0xD7:
                continue
            if pos + 2 > len(data):
                break
            size = struct.unpack_from(">H", data, pos)[0]
            require(size >= 2 and pos + size <= len(data), f"{filename}: malformed JPEG segment")
            if marker in (0xC0, 0xC1, 0xC2, 0xC3, 0xC5, 0xC6, 0xC7, 0xC9, 0xCA, 0xCB, 0xCD, 0xCE, 0xCF):
                require(size >= 7, f"{filename}: malformed JPEG frame")
                height, width = struct.unpack_from(">HH", data, pos + 3)
                break
            pos += size
        require(width > 0 and height > 0, f"{filename}: JPEG dimensions could not be read")
    else:
        raise AssetValidationError(f"{filename}: only embedded PNG/JPEG textures are supported")
    require(width > 0 and height > 0, f"{filename}: invalid image dimensions")
    return width, height

def inspect_glb(doc: dict[str, Any], binary: bytes, filename: str) -> dict[str, int]:
    accessors = doc.get("accessors", [])
    require(isinstance(accessors, list), f"{filename}: accessors must be an array")
    triangles, uv_sets = 0, set()
    for mesh in doc.get("meshes", []):
        require(isinstance(mesh, dict), f"{filename}: malformed mesh")
        for primitive in mesh.get("primitives", []):
            require(isinstance(primitive, dict), f"{filename}: malformed primitive")
            mode = primitive.get("mode", 4)
            require(mode in (4, 5, 6), f"{filename}: only triangle primitives are supported")
            accessor_index = primitive.get("indices")
            if accessor_index is None:
                accessor_index = primitive.get("attributes", {}).get("POSITION")
            require(isinstance(accessor_index, int) and 0 <= accessor_index < len(accessors),
                    f"{filename}: primitive has no valid index/position accessor")
            count = accessors[accessor_index].get("count")
            require(isinstance(count, int) and count >= 0, f"{filename}: invalid accessor count")
            triangles += count // 3 if mode == 4 else max(0, count - 2)
            attrs = primitive.get("attributes", {})
            require(isinstance(attrs, dict), f"{filename}: malformed primitive attributes")
            for semantic, uv_index in attrs.items():
                match = re.fullmatch(r"TEXCOORD_(\d+)", semantic)
                if not match:
                    continue
                uv_sets.add(int(match.group(1)))
                require(isinstance(uv_index, int) and 0 <= uv_index < len(accessors),
                        f"{filename}: {semantic} accessor is invalid")
                bounds = accessors[uv_index]
                minimum, maximum = bounds.get("min"), bounds.get("max")
                if minimum is not None and maximum is not None:
                    require(isinstance(minimum, list) and isinstance(maximum, list)
                            and len(minimum) >= 2 and len(maximum) >= 2,
                            f"{filename}: {semantic} min/max metadata is malformed")
                    require(all(isinstance(v, (int, float)) for v in minimum[:2] + maximum[:2]),
                            f"{filename}: {semantic} bounds must be numeric")
                    require(minimum[0] >= -0.001 and minimum[1] >= -0.001
                            and maximum[0] <= 1.001 and maximum[1] <= 1.001,
                            f"{filename}: {semantic} UV bounds exceed 0..1; tiling needs explicit review")
    images = doc.get("images", [])
    require(isinstance(images, list), f"{filename}: images must be an array")
    max_dimension = 0
    for image in images:
        require(isinstance(image, dict), f"{filename}: malformed image")
        width, height = image_dimensions(embedded_image_bytes(image, doc, binary, filename), filename)
        max_dimension = max(max_dimension, width, height)
    materials = doc.get("materials", [])
    require(isinstance(materials, list), f"{filename}: materials must be an array")
    return {"triangles": triangles, "max_texture_dimension": max_dimension,
            "material_count": len(materials), "uv_sets": len(uv_sets)}

def validate_manifest(manifest_path: Path, asset_root: Path, allow_pending_rights: bool = False) -> list[str]:
    try:
        manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    except (OSError, UnicodeDecodeError, json.JSONDecodeError) as exc:
        raise AssetValidationError(f"cannot read manifest: {exc}") from exc
    require(isinstance(manifest, dict), "manifest root must be a JSON object")
    require(manifest.get("schema_version") == SCHEMA_VERSION, f"schema_version must be {SCHEMA_VERSION}")
    campus_id = manifest.get("campus_id")
    require(isinstance(campus_id, str) and re.fullmatch(r"[a-z0-9][a-z0-9._-]{2,100}", campus_id) is not None,
            "campus_id must be a stable lowercase identifier")
    assets = manifest.get("assets")
    require(isinstance(assets, list), "assets must be an array")
    ids, paths, messages = set(), set(), []
    for i, asset in enumerate(assets):
        label = f"assets[{i}]"
        require(isinstance(asset, dict), f"{label} must be an object")
        aid, kind, relative = asset.get("id"), asset.get("kind"), asset.get("file")
        require(isinstance(aid, str) and re.fullmatch(r"[a-z0-9][a-z0-9_-]{1,63}", aid) is not None,
                f"{label}.id must be a stable lowercase identifier")
        require(aid not in ids, f"duplicate asset id: {aid}")
        ids.add(aid)
        require(isinstance(kind, str) and kind in TRIANGLE_BUDGETS, f"{label}.kind is unsupported")
        require(isinstance(relative, str), f"{label}.file must be a string")
        require(relative not in paths, f"duplicate asset file: {relative}")
        path = safe_asset_path(asset_root, relative)
        paths.add(relative)
        require(path.stat().st_size <= MAX_FILE_BYTES, f"{relative}: exceeds {MAX_FILE_BYTES} byte file budget")
        digest = asset.get("sha256")
        require(isinstance(digest, str) and re.fullmatch(r"[0-9a-f]{64}", digest) is not None,
                f"{label}.sha256 must be a lowercase SHA-256 digest")
        require(hashlib.sha256(path.read_bytes()).hexdigest() == digest, f"{relative}: SHA-256 mismatch")
        source = asset.get("source")
        require(isinstance(source, dict), f"{label}.source must be an object")
        for field in ("reference", "creator", "license"):
            require(isinstance(source.get(field), str) and bool(source[field].strip()),
                    f"{label}.source.{field} is required")
        rights = source.get("rights_status")
        require(isinstance(rights, str) and rights in {"approved", "permission_granted", "original", "public_domain", "pending"},
                f"{label}.source.rights_status is invalid")
        require(allow_pending_rights or rights != "pending",
                f"{relative}: rights status is pending; do not ship unapproved assets")
        tech = asset.get("technical")
        require(isinstance(tech, dict), f"{label}.technical must be an object")
        budgets = {"triangles": (1, TRIANGLE_BUDGETS[kind]), "max_texture_dimension": (0, MAX_TEXTURE_DIMENSION),
                   "lod_levels": (0, MAX_LOD_LEVELS), "material_count": (0, 128), "uv_sets": (0, 4)}
        triangle_value = tech.get("triangles")
        require(isinstance(triangle_value, int) and triangle_value > 0,
                f"{label}.technical.triangles must be positive")
        require(triangle_value <= TRIANGLE_BUDGETS[kind],
                f"{relative}: triangle budget exceeded ({triangle_value} > {TRIANGLE_BUDGETS[kind]})")
        for field, (low, high) in budgets.items():
            if field == "triangles":
                continue
            value = tech.get(field)
            require(isinstance(value, int) and low <= value <= high,
                    f"{label}.technical.{field} must be {low}..{high}")
        collision = tech.get("collision")
        require(isinstance(collision, str) and collision in ALLOWED_COLLISION, f"{label}.technical.collision is invalid")
        glb, binary = read_glb(path)
        actual = inspect_glb(glb, binary, relative)
        require(actual["triangles"] > 0, f"{relative}: GLB contains no triangle geometry")
        for field, value in actual.items():
            require(value == tech[field],
                    f"{relative}: manifest {field} {tech[field]} does not match GLB value {value}")
        require(actual["max_texture_dimension"] <= MAX_TEXTURE_DIMENSION,
                f"{relative}: embedded texture exceeds {MAX_TEXTURE_DIMENSION}px")
        messages.append(f"OK {aid}: {relative} ({actual['triangles']:,} triangles, {actual['material_count']} materials, {actual['uv_sets']} UV sets, max texture {actual['max_texture_dimension']}px)")
    if not assets:
        messages.append("WARN: no production assets registered yet; reference collection/modeling is pending")
    return messages

def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--manifest", type=Path, required=True)
    parser.add_argument("--root", type=Path, default=None)
    parser.add_argument("--allow-pending-rights", action="store_true",
                        help="Local review only; never treat this as release approval")
    args = parser.parse_args()
    try:
        messages = validate_manifest(args.manifest, args.root or args.manifest.parent, args.allow_pending_rights)
    except AssetValidationError as exc:
        print(f"ASSET VALIDATION FAILED: {exc}", file=sys.stderr)
        return 1
    for message in messages:
        print(message)
    print(f"Asset validation passed: {sum(m.startswith('OK ') for m in messages)} asset(s).")
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
