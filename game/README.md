# Godot client

This folder contains the Android game client.

## Open the project
1. Install **Godot 4.8 stable (Standard/GDScript build)**.
2. Import/open this folder in Godot.
3. Run the project. The current main scene is intentionally an empty 3D root.
4. Follow [Android setup](../docs/ANDROID_SETUP.md) before configuring a device export.

Gameplay and domain code belong in their owning modules. Scenes must not own persistence or HTTP logic. Do not add downloaded GDScript/native code to campus packages. Keep generated `.godot/` data and export presets out of Git. Never commit signing keys or secrets.

The main gameplay implementation is intentionally not scaffolded here.