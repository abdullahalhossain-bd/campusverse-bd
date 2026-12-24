# CampusVerse BD

A multi-campus, Android-first 3D college-life simulator set in Bangladesh.

## Product direction

- Initial campus: Government Syed Hatem Ali College, Barishal.
- Future campuses are added through a secure web Admin Panel as versioned content packages.
- Real-campus-inspired layouts preserve recognizable landmarks while allowing gameplay-friendly adjustments.
- Realistic-stylized 3D visuals, realistic South Asian fictional characters, Bangla and English.
- Offline-first gameplay after campus content has been downloaded.

## Engineering principles

1. Build one reusable game platform, not one app per college.
2. Keep core gameplay code in the signed client; downloadable campus packages contain validated data and assets only.
3. Separate Presentation, Application, Domain, Infrastructure, Content Runtime and Platform Adapter layers.
4. Do not execute downloaded scripts or native code.
5. Validate package schema, compatibility, signature/hash and asset references before installation.
6. Prove Android performance and package-loading behavior on physical devices before locking technical choices.
7. Audit third-party code, license, maintenance and compatibility before integration.

## Planned stack

- Game: Godot 4.8 stable / GDScript for the initial prototype; GL Compatibility is provisional pending physical-device benchmarks.
- 3D authoring: Blender; runtime interchange: glTF/GLB where appropriate.
- Admin CMS candidate: Directus (pending license, deployment and workflow validation).
- API: dedicated game-facing service.
- Database: PostgreSQL.
- Asset delivery: S3-compatible object storage + CDN.
- CI: GitHub Actions.

## Repository layout

```text
game/                 Godot Android client
campus-content/       Authored campus source content
admin/                CMS configuration and extensions
services/game-api/    Game catalog and package API
services/package-validator/
tools/                Asset pipeline and package builder
infrastructure/       Database, storage and deployment
docs/                 Architecture, ADRs, API and roadmap
```

## Current status

Repository bootstrap is in place. Godot 4.8 headless project import/run smoke CI has passed. Android export and physical-device validation are still pending. No third-party runtime dependency is approved for production yet.

See:
- [Architecture](docs/ARCHITECTURE.md)
- [Development roadmap](docs/ROADMAP.md)
- [Repository audit](docs/REPOSITORY_AUDIT.md)
- [Architecture decisions](docs/decisions/README.md)

## Development rule

Deliver one tested vertical slice at a time: third-person movement → one recognizable campus area → one NPC interaction → one quest → save/load → Android device validation.
