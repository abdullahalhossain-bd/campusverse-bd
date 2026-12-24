#!/usr/bin/env python3
"""Dependency-free validator for CampusVerse campus GLB asset manifests."""
from __future__ import annotations
import argparse, hashlib, json, re, struct, sys
from pathlib import Path, PurePosixPath
from typing import Any

SCHEMA_VERSION = 1
MAX_FILE_BYTES = 25 * 1024 * 1024
MAX_TEXTURE_DIMENSION = 2048
MAX_LOD_LEVELS = 3
TRIANGLE_BUDGETS = {"building": 50000, "prop": 12000, "vegetation": 8000, "character": 30000, "decoration": 8000, "vehicle": 20000}
ALLOWED_COLLISION = {"none", "primitive", "convex"}
ALLOWED_RIGHTS = {"approved", "permission_granted", "original", "public_domain", "pending"}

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

def read_glb(path: Path) -> dict[str, Any]:
    data = path.read_bytes()
    require(len(data) >= 20, f"{path.name}: GLB is too small")
    magic, version, declared = struct.unpack_from("<4sII", data, 0)
    require(magic == b"glTF", f"{path.name}: invalid GLB magic")
    require(version == 2, f"{path.name}: only GLB 2.0 is supported")
    require(declared == len(data), f"{path.name}: GLB length header does not match file size")
    offset, index, document = 12, 0, None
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
        index += 1
    require(offset == len(data) and isinstance(document, dict), f"{path.name}: missing or malformed GLB JSON chunk")
    require(isinstance(document.get("asset"), dict) and document["asset"].get("version") == "2.0",
            f"{path.name}: glTF asset.version must be '2.0'")
    for group in ("buffers", "images"):
        for item in document.get(group, []):
            require(isinstance(item, dict), f"{path.name}: malformed {group} entry")
            uri = item.get("uri")
            require(uri is None or uri.startswith("data:"), f"{path.name}: external {group} URI is forbidden")
    return document

def triangle_count(document: dict[str, Any], filename: str) -> int:
    accessors, total = document.get("accessors", []), 0
    for mesh in document.get("meshes", []):
        for primitive in mesh.get("primitives", []):
            mode = primitive.get("mode", 4)
            require(mode in (4, 5, 6), f"{filename}: only triangle primitives are supported")
            accessor = primitive.get("indices")
            if accessor is None:
                accessor = primitive.get("attributes", {}).get("POSITION")
            require(isinstance(accessor, int) and 0 <= accessor < len(accessors),
                    f"{filename}: primitive has no valid index/position accessor")
            count = accessors[accessor].get("count")
            require(isinstance(count, int) and count >= 0, f"{filename}: invalid accessor count")
            total += count // 3 if mode == 4 else max(0, count - 2)
    return total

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
        require(isinstance(rights, str) and rights in ALLOWED_RIGHTS, f"{label}.source.rights_status is invalid")
        require(allow_pending_rights or rights != "pending",
                f"{relative}: rights status is pending; do not ship unapproved assets")
        tech = asset.get("technical")
        require(isinstance(tech, dict), f"{label}.technical must be an object")
        triangles = tech.get("triangles")
        require(isinstance(triangles, int) and triangles > 0, f"{label}.technical.triangles must be positive")
        require(triangles <= TRIANGLE_BUDGETS[kind],
                f"{relative}: triangle budget exceeded ({triangles} > {TRIANGLE_BUDGETS[kind]})")
        texture = tech.get("max_texture_dimension")
        require(isinstance(texture, int) and 0 < texture <= MAX_TEXTURE_DIMENSION,
                f"{label}.technical.max_texture_dimension must be 1..{MAX_TEXTURE_DIMENSION}")
        lod = tech.get("lod_levels")
        require(isinstance(lod, int) and 0 <= lod <= MAX_LOD_LEVELS,
                f"{label}.technical.lod_levels must be 0..{MAX_LOD_LEVELS}")
        collision = tech.get("collision")
        require(isinstance(collision, str) and collision in ALLOWED_COLLISION, f"{label}.technical.collision is invalid")
        glb = read_glb(path)
        actual = triangle_count(glb, relative)
        require(actual > 0, f"{relative}: GLB contains no triangle geometry")
        require(actual == triangles, f"{relative}: manifest triangle count {triangles} does not match GLB count {actual}")
        messages.append(f"OK {aid}: {relative} ({actual:,} triangles, {path.stat().st_size:,} bytes)")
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
