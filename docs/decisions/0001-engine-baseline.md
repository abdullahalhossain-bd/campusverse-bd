# ADR 0001: Godot engine baseline

- Status: Accepted for initial prototype; re-evaluate after Android smoke tests.
- Date: 2026-12-24.

## Context

The game is an Android-first 3D open-world college-life simulator. We need a stable GDScript engine baseline, reproducible imports and a documented Android export toolchain.

## Decision

Use **Godot 4.8 stable (Standard/GDScript build)** for the initial project. Do not use 4.9 dev snapshots for production work. The repository bootstrap uses the GL Compatibility renderer provisionally.

## Rationale

- Godot 4.8 is the current stable release on the decision date.
- Godot 4.9 is a development snapshot, not a production release.
- Standard/GDScript avoids introducing a C# runtime/toolchain before a demonstrated need.
- Compatibility renderer is a conservative initial setting for broad Android device reach; this is not a final renderer benchmark.

## Consequences

- Local editor and CI must use the same 4.8 stable patch.
- Android SDK/NDK/JDK versions must follow the matching Godot 4.8 export documentation.
- Benchmark Compatibility and Mobile renderers on physical low/mid/high devices before renderer lock.
- Revisit this ADR when a Godot 4.8 patch release or new stable minor release changes the baseline.

## Evidence

- https://godotengine.org/download/archive/
- https://docs.godotengine.org/en/stable/about/release_policy.html
