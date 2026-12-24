# Android development setup (Godot 4.8)

This is the setup baseline for the first Android export proof-of-concept. Verify the official documentation again when upgrading the engine or Android toolchain.

## 1. Install the editor

- Install **Godot 4.8 stable — Standard (GDScript)**, not a development/preview build.
- Import the `game/` folder.
- Do not use Godot 4.9 dev snapshots for production work.

## 2. Configure Android build tools

Godot 4.8 adds an editor-assisted Android/Java SDK setup flow on desktop:

1. Open the project in Godot.
2. Select **Project → Install Android Build Template** only if the chosen export path requires it.
3. Open **Project → Export** and add an Android preset.
4. Use the Android SDK setup action offered by the editor, or configure the SDK paths manually in Editor Settings.
5. Follow the official Godot Android export guide for the exact SDK/NDK/JDK versions supported by the installed 4.8 patch.

Manual setup guidance in the current stable documentation recommends OpenJDK 17 and provides the matching Android SDK/NDK package versions. Prefer the editor's version-matched setup instructions over copying old SDK versions from tutorials.

## 3. First device smoke test

- Enable Android Developer Options and USB debugging on a test device.
- Create a debug Android export preset.
- Install and launch the APK.
- Confirm launch, orientation, touch input, pause/resume and clean exit.
- Record device model, Android version, GPU, RAM, renderer, FPS and any errors in the test report.
- Repeat on at least one lower-end device before choosing production rendering settings.

## 4. Renderer decision

The project currently uses **GL Compatibility** as a conservative bootstrap, not a final performance decision. It is intended to maximize reach across devices. Benchmark it against the Mobile renderer on representative low/mid/high Android devices before locking the renderer.

Do not change the renderer based only on desktop editor performance.

## 5. Signing and release

- Debug builds may use the debug signing configuration.
- Release signing keys and passwords must stay outside Git and CI logs.
- Store signing material in a protected secret manager when release automation is introduced.
- Validate the final Android App Bundle/APK on physical devices before distribution.

## Official references

- Godot Android export: https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html
- Godot download archive: https://godotengine.org/download/archive/
- Android game development with Godot: https://developer.android.com/games/engines/godot/godot-configure

## Not yet verified

No Android SDK setup, APK export, physical-device run or performance benchmark has been performed from this repository setup. Treat those as the next local validation tasks.
