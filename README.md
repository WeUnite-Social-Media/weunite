# WeUnite Monorepo

WeUnite is a social platform for athletes, companies, opportunities, and community interaction. This repository contains the web app, Spring Boot API, mobile shell, shared contracts, tooling packages, docs, and local infrastructure.

## Project Shape

- `apps/web`: Vite + React web client.
- `apps/api`: Spring Boot API for auth, domain logic, persistence, moderation, reporting, chat, and WebSocket flows.
- `apps/mobile`: Flutter mobile app.
- `packages/contracts`: shared TypeScript contracts for web and mobile.
- `packages/eslint-config`: shared ESLint flat configs.
- `packages/typescript-config`: shared TypeScript configs.
- `docs`: stable architecture notes and runbooks.
- `infra`: Docker and local development infrastructure.
- `tmp`: ignored local notes and runtime files.

## Prerequisites

- Node.js 22 with Corepack enabled.
- pnpm 10.x through the pinned version in `package.json`.
- Java 17+.
- Docker Desktop with Docker Compose.
- PostgreSQL 15+ only when using a native database instead of Docker.

## Quick Start

Run commands from the repository root.

```powershell
corepack enable
corepack pnpm install
Copy-Item .env.example .env
```

Fill in `.env`, then choose a runtime:

```powershell
corepack pnpm dev
```

This starts the web and API locally. Use Docker for PostgreSQL when you do not have a native database running:

```powershell
corepack pnpm dev:docker:db
corepack pnpm dev
```

Main local URLs:

- Web: `http://localhost:3000`
- API: `http://localhost:8080/api`
- PostgreSQL: `localhost:5432`

## Athlete and Professional Profiles

Personal accounts can switch between athlete and professional modes from
**Edit profile**. Each mode keeps its own skills, and the active mode determines
which skills appear on the profile. Athlete mode can apply to tryouts;
professional mode can apply to employment opportunities. Club and company
accounts remain separate.

## Windows Desktop App

Download the prebuilt Windows executable from the
[latest GitHub Release](https://github.com/WeUnite-Social-Media/weunite/releases/latest).
Docker Desktop is required to run it; see the guide below for first-launch and
configuration details.

Build the portable desktop executable from the repository root:

```powershell
pnpm install
pnpm desktop:build
```

After the build, open `apps/desktop/release/WeUnite-1.0.2-Windows.exe`. It runs
in its own window, so you do not need to open a browser or enter a localhost URL.
Docker Desktop is required; the app attempts to start it if its engine is
stopped. On first launch, select the repository's `.env` if the app does not
find it automatically. The file is read locally and is not bundled into the
executable.

The first startup downloads the PostgreSQL image and builds the API; allow up to
20 minutes after Docker is ready. Later startups should be faster. The database
persists in a local Docker volume. Email verification and image uploads still
require working SMTP and Cloudinary settings. For details and troubleshooting,
see the [Windows Desktop App Guide](apps/desktop/README.md).

## Main Commands

- `corepack pnpm dev`: start web and API locally.
- `corepack pnpm dev:local`: start web and API locally.
- `corepack pnpm dev:local:web`: start only the web app locally.
- `corepack pnpm dev:local:api`: start only the API locally.
- `corepack pnpm dev:local:mobile`: start the mobile shell.
- `corepack pnpm dev:local:check-db`: validate native PostgreSQL setup.
- `corepack pnpm dev:local:jwt-keys`: generate local RSA JWT keys into `.env`.
- `corepack pnpm dev:docker`: start web, API, and PostgreSQL in Docker.
- `corepack pnpm dev:docker:db`: start only PostgreSQL in Docker.
- `corepack pnpm dev:docker:down`: stop the default Docker development stack.
- `corepack pnpm desktop:build`: build the portable Windows desktop executable.
- `corepack pnpm lint`: run lint checks.
- `corepack pnpm typecheck`: run type checks.
- `corepack pnpm test`: run tests.
- `corepack pnpm build`: build the workspace.
- `corepack pnpm check`: run lint, typecheck, test, and build.

For every Docker combination, environment details, and troubleshooting notes, see [Docker Development Guide](docs/docker.md).
For the local Windows desktop app, prerequisites, and security details, see [Desktop App Guide](apps/desktop/README.md).

## Environment

The recommended local configuration source is the root `.env`, copied from [.env.example](.env.example). Docker Compose reads this root file. App-level `.env` files under `apps/api` and `apps/web` can be used for local app overrides.

Important defaults:

- `VITE_API_URL=http://localhost:8080`
- `VITE_WS_URL=http://localhost:8080/ws`
- `VITE_MEDIA_URL=http://localhost:8080`
- `WEB_HOST_PORT=3000`
- `API_HOST_PORT=8080`
- `DB_HOST=localhost`
- `DB_PORT=5432`
- `DB_NAME=weunite`

## Documentation

- [Docker Development Guide](docs/docker.md)
- [Local Development Notes](docs/local-development.md)
- [Java API Local and Docker Runtime Guide](docs/docker-java-localhost.md)
- [Architecture Notes](docs/architecture/)
- [Domain Notes](docs/domains/)

Start with [AGENTS.md](AGENTS.md) for repository-wide operating notes.
