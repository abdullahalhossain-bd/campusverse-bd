# ADR 0002: campus package format

- Status: Proposed / not decided.
- Date: 2026-12-24.

## Context
New campuses must be downloadable without a new APK for ordinary content updates. Packages must not execute arbitrary code.

## Options
1. Godot PCK runtime loading.
2. Data-driven GLB + JSON with trusted runtime scene builders.
3. A hybrid, only if resource types and loader paths are explicitly allowlisted.

## Decision
No production format is selected yet.

## Required proof
- Load a sample package on Android using the pinned Godot version.
- Verify package signature and per-file hashes before loading.
- Prove no downloaded script/native code can run.
- Test interrupted download, corruption, rollback and offline launch.
- Compare load time, memory, patch size and asset reuse.
- Record security review before implementation.

Non-negotiable: campus content is data/assets only. No downloaded GDScript, native libraries, plugins or executable extensions.