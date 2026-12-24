# Presentation Layer

Scalable, Android-first **Presentation Architecture & UI Foundation** for **CampusVerse BD**.

## Boundaries

- Depends ONLY on `game/scripts/application/` use cases/contracts and `game/scripts/domain/` models.
- Never accesses `FileAccess`, `DirAccess`, `HTTPRequest`, `LocalSaveStore`, `AtomicFileStore`, `InstalledCampusStore`, or database/network clients directly.
- No global autoload singletons; screens and controllers use explicit dependency injection via `ScreenRegistry` factory `Callable`s.

## Layout

- `state/ui_state.gd` — `IDLE`, `LOADING`, `READY`, `EMPTY`, `ERROR` lifecycle state.
- `localization/localization_service.gd` — Bangla/English key lookup, runtime switching, EN fallback, and `[key]` missing-key sentinel.
- `input/input_intent.gd` — device-agnostic intent model (`TOUCH`, `KEYBOARD_MOUSE`, `GAMEPAD`).
- `navigation/screen_registry.gd` & `screen_navigator.gd` — screen registration, push/replace/back navigation, transition cleanup, and shared `UiState`.
- `theme/ui_theme_builder.gd` — lightweight mobile-first `Theme` factory (`>= 48px` touch targets, optional Bangla `Font` fallback).
- `components/` — `CvScreen`, `CvLoadingOverlay`, `CvErrorBanner`, `CvConfirmDialog`.
- `screens/cv_main_menu_screen.gd` — localized main menu foundation screen.
- `controllers/campus_entry_controller.gd` — invokes `EnterCampusUseCase` cleanly.

## Running Presentation tests

```bash
godot --headless --path game -s res://tests/presentation/run_presentation_tests.gd
```
