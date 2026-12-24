# Script organization

Suggested modules:

- `presentation/` — UI and scene-facing controllers.
- `application/` — use cases and orchestration.
- `domain/` — engine-independent game rules and models.
- `infrastructure/` — persistence, networking and repositories.
- `content_runtime/` — manifest validation and campus content loading.
- `platform/` — Android/device adapters.

Do not create cross-layer shortcuts. See [Architecture](../../docs/ARCHITECTURE.md).
