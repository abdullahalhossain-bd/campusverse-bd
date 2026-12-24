# Campus package contract — draft v0

Status: design contract for prototyping, not a finalized production schema.

## Package rules

- One immutable package version belongs to one stable campus ID.
- Package contents are data and media assets only. No GDScript, native library, executable, plugin or arbitrary code.
- All paths are relative to package root; reject absolute paths, traversal segments, symlinks and duplicate normalized paths.
- Every file is listed with byte size and SHA-256.
- Manifest signature is verified against a public key embedded in the trusted game client or delivered through a separately trusted key-rotation mechanism.
- Validate schema version and minimum client version before install.
- Download to a temporary directory; verify all files; run content-reference checks; then atomically activate.
- Keep the previous known-good version until the new version passes load validation.
- A package must never be allowed to overwrite client code, save data, configuration or another campus package.

## Draft manifest example

```json
{
  "schema_version": 1,
  "campus_id": "bd.barishal.govt_syed_hatem_ali_college",
  "package_version": "0.1.0",
  "minimum_client_version": "0.1.0",
  "display_name": {
    "en": "Government Syed Hatem Ali College",
    "bn": "সরকারি সৈয়দ হাতেম আলী কলেজ"
  },
  "entry_scene": "scenes/campus_entry.tscn",
  "files": [
    {
      "path": "scenes/campus_entry.tscn",
      "size_bytes": 1234,
      "sha256": "REPLACE_WITH_REAL_64_HEX_SHA256"
    }
  ],
  "signature": {
    "algorithm": "ed25519",
    "key_id": "campus-package-signing-2026-01",
    "value": "BASE64_SIGNATURE_OVER_CANONICAL_MANIFEST"
  }
}
```

This example is illustrative; the placeholder hash/signature is invalid and must never be accepted by a validator.

## Validation checklist

- [ ] Manifest parses and matches the versioned schema.
- [ ] Campus ID and version are valid and immutable.
- [ ] Minimum client version is supported.
- [ ] Entry scene exists and is an allowed resource type.
- [ ] File paths are normalized and safe.
- [ ] File count, individual size and total uncompressed size are within configured limits.
- [ ] Every listed file exists and every package file is listed.
- [ ] SHA-256 values match actual bytes.
- [ ] Signature is valid and key ID is trusted/not revoked.
- [ ] Scene/resource references stay within the package or an explicit shared-asset allowlist.
- [ ] No scripts, native code, executable content or unapproved resource types are present.
- [ ] Package loads in a sandboxed test project before publish.

## Open technical question

Godot PCK loading versus GLB + JSON-driven scene assembly remains undecided. The final format must preserve the no-downloaded-code rule and pass Android tests. See architecture ADRs.
