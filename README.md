# WeUnite Monorepo

WeUnite is a social platform for athletes, companies, opportunities, and community interaction. This repository contains the web app, Spring Boot API, Flutter mobile app, shared contracts, tooling packages, docs, and local infrastructure.

## Project Shape

- `apps/web`: Vite + React web client.
- `apps/api`: Spring Boot API for auth, domain logic, persistence, moderation, reporting, chat, and WebSocket flows.
- `apps/mobile`: Flutter (Dart) mobile client, Android first.
- `packages/contracts`: shared TypeScript contracts for web clients.
- `packages/eslint-config`: shared ESLint flat configs.
- `packages/typescript-config`: shared TypeScript configs.
- `docs`: stable architecture notes and runbooks.
- `infra`: Docker and local development infrastructure.
- `tmp`: ignored local notes and runtime files.

## Prerequisites

Web + API:

- Node.js 22 with Corepack enabled.
- pnpm 10.x through the pinned version in `package.json`.
- Java 17+.
- Docker Desktop with Docker Compose.
- PostgreSQL 15+ only when using a native database instead of Docker.

Mobile (only if you run the app):

- Flutter SDK (stable) — the app requires Dart `>=3.4`.
- Android Studio with Android SDK, platform-tools (`adb`), and the NDK version Gradle asks for on the first build (install it from the SDK Manager).
- An Android emulator or an Android phone with Developer options enabled.

Check the mobile toolchain with `flutter doctor -v` and fix every ✗ under "Flutter" and "Android toolchain" (`flutter doctor --android-licenses` accepts the licenses).

## Initial Setup

Run commands from the repository root.

```powershell
corepack enable
corepack pnpm install
Copy-Item .env.example .env   # macOS/Linux: cp .env.example .env
corepack pnpm dev:local:jwt-keys
```

Then fill in the rest of `.env` (database credentials, mail, `CLOUDINARY_URL`). Placeholders let the API boot; image uploads and e-mail codes only work with real credentials. Never commit `.env`.

For mobile, also run once:

```powershell
cd apps/mobile
flutter pub get
```

## Run Web + API

```powershell
corepack pnpm dev
```

This starts the web and API locally. Use Docker for PostgreSQL when you do not have a native database running:

```powershell
corepack pnpm dev:docker:db
corepack pnpm dev
```

Or run everything in Docker with `corepack pnpm dev:docker`.

Main local URLs:

- Web: `http://localhost:3000`
- API: `http://localhost:8080/api`
- WebSocket: `http://localhost:8080/ws`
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

After the build, open `apps/desktop/release/WeUnite-1.0.8-Windows.exe`. It runs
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

## Run Mobile

The app always needs the API running (see above; `corepack pnpm dev:local:api` or `corepack pnpm dev:docker:api-db` is enough). It does not use `.env`: the API address is passed at build time through two variables, `WEUNITE_API_URL` (REST) and `WEUNITE_WS_URL` (chat and notifications), usually from a JSON file in `apps/mobile/config/`:

| File                      | Target                    | Address                                                     |
| ------------------------- | ------------------------- | ----------------------------------------------------------- |
| `config/dev.json`         | Android emulator          | `http://10.0.2.2:8080` (the host as seen from the emulator) |
| `config/lan.json`         | Physical phone over Wi-Fi | `http://<your-computer-ip>:8080` (git-ignored)              |
| `config/lan.example.json` | Template for `lan.json`   | —                                                           |

Without these variables the app falls back to `10.0.2.2`, which only works on the emulator. All commands below run inside `apps/mobile`. While `flutter run` is active, press `r` for hot reload and `q` to quit.

### Emulator

```powershell
flutter emulators                       # list emulators
flutter emulators --launch <emulator-id>
flutter run --dart-define-from-file=config/dev.json
```

`corepack pnpm dev:local:mobile` from the root runs the same thing.

### Prepare a physical phone (once)

1. Settings > About phone > tap "Build number" 7 times (Xiaomi/POCO: "HyperOS/MIUI version").
2. Settings > Developer options > turn on **USB debugging** (Xiaomi/POCO: also **Install via USB**, which needs a Mi account).
3. For cable use, set the USB mode to **File transfer (MTP)** and accept "Allow USB debugging?" with "Always allow".
4. `adb devices -l` must show the phone as `device` (`unauthorized` means the prompt was not accepted).

### Physical phone with cable (USB)

No IP needed: `adb reverse` makes the phone's `localhost:8080` reach your computer.

```powershell
adb reverse tcp:8080 tcp:8080
flutter run -d <device-id> --dart-define=WEUNITE_API_URL=http://localhost:8080/api --dart-define=WEUNITE_WS_URL=http://localhost:8080/ws
```

Run `adb reverse` again every time you reconnect the cable. `<device-id>` comes from `flutter devices`.

### Physical phone without cable (Wi-Fi)

Phone and computer must be on the same Wi-Fi network.

1. Find your computer's IP (`ipconfig` on Windows, `ip addr` / `ifconfig` on Linux/macOS).
2. Copy `config/lan.example.json` to `config/lan.json` and replace `<IP-DA-MAQUINA>` with that IP. Update it whenever your IP changes.
3. Allow port 8080 through the firewall. On Windows, in an admin PowerShell:

   ```powershell
   New-NetFirewallRule -DisplayName "WeUnite API 8080" -Direction Inbound -Protocol TCP -LocalPort 8080 -Action Allow -Profile Private
   ```

4. Connect `adb` over Wi-Fi (Android 11+): Developer options > **Wireless debugging** > **Pair device with pairing code**, then:

   ```powershell
   adb pair <phone-ip>:<pairing-port>     # enter the code shown on the phone
   adb connect <phone-ip>:<debug-port>    # port shown on the Wireless debugging screen
   ```

   Alternatively, connect the cable only for the first install and run the app from the phone afterwards.

5. Run:

   ```powershell
   flutter run -d <device-id> --dart-define-from-file=config/lan.json
   ```

Check that the phone reaches the API by opening `http://<your-computer-ip>:8080/api/posts/get` in the phone's browser (200 or 401 means it is reachable).

### Profile mode (performance)

Profile mode only runs on physical devices and uses `config/lan.json`:

```powershell
corepack pnpm --filter @weunite/mobile dev:profile
```

### Share an APK

```powershell
flutter build apk --debug --dart-define-from-file=config/lan.json
# output: build/app/outputs/flutter-apk/app-debug.apk
```

Send the APK and install it on the phone (allow "Install unknown apps"). It only works while it can reach the API address baked into it, so on `lan.json` it needs the same network and your API running. Release builds (`--release`) block plain `http://`, so they need an API served over HTTPS.

## Main Commands

- `corepack pnpm dev`: start web and API locally.
- `corepack pnpm dev:local:web`: start only the web app locally.
- `corepack pnpm dev:local:api`: start only the API locally.
- `corepack pnpm dev:local:mobile`: run the mobile app on the emulator.
- `corepack pnpm dev:local:check-db`: validate native PostgreSQL setup.
- `corepack pnpm dev:local:jwt-keys`: generate local RSA JWT keys into `.env`.
- `corepack pnpm dev:docker`: start web, API, and PostgreSQL in Docker.
- `corepack pnpm dev:docker:db`: start only PostgreSQL in Docker.
- `corepack pnpm dev:docker:api-db`: start API and PostgreSQL in Docker.
- `corepack pnpm dev:docker:down`: stop the default Docker development stack.
- `corepack pnpm desktop:build`: build the portable Windows desktop executable.
- `corepack pnpm lint`: run lint checks.
- `corepack pnpm typecheck`: run type checks.
- `corepack pnpm test`: run tests.
- `corepack pnpm build`: build the workspace.

- `corepack pnpm lint` / `typecheck` / `test` / `build`: run each check across the workspace (mobile included).
- `corepack pnpm check`: run lint, typecheck, test, and build.

Mobile only (`corepack pnpm --filter @weunite/mobile <script>`):

- `lint`: `flutter analyze`.
- `test`: `flutter test`.
- `build`: release APK build against the emulator config (build check).
- `codegen`: regenerate `*.g.dart` after changing a DTO.
- `contracts:update`: refresh `openapi/weunite-api.json` from a running API.

For every Docker combination, environment details, and troubleshooting notes, see [Docker Development Guide](docs/docker.md).
For the local Windows desktop app, prerequisites, and security details, see [Desktop App Guide](apps/desktop/README.md).

## Environment

The root `.env`, copied from [.env.example](.env.example), configures the API, the web app, and Docker Compose. App-level `.env` files under `apps/api` and `apps/web` can be used as local overrides. The mobile app is configured only through `apps/mobile/config/*.json` (see [Run Mobile](#run-mobile)).

Important defaults:

- `VITE_API_URL=http://localhost:8080`
- `VITE_WS_URL=http://localhost:8080/ws`
- `VITE_MEDIA_URL=http://localhost:8080`
- `WEB_HOST_PORT=3000`
- `API_HOST_PORT=8080`
- `DB_HOST=localhost`
- `DB_PORT=5432`
- `DB_NAME=weunite`

Without real SMTP credentials no confirmation code is e-mailed; read it from the database instead:

```powershell
docker exec weunite-postgres psql -U postgres -d weunite -t -A -c "select verification_token from tb_user where email='<email>'"
```

## Mobile Troubleshooting

- **Phone not listed** (`adb devices` / `flutter devices`): charge-only cable, USB debugging off, or USB mode not set to file transfer. Try `adb kill-server; adb start-server`.
- **`INSTALL_FAILED_USER_RESTRICTED`** (Xiaomi/POCO): enable "Install via USB", or install manually:

  ```powershell
  flutter build apk --debug --dart-define-from-file=config/lan.json
  adb install -r -t build/app/outputs/flutter-apk/app-debug.apk
  flutter attach -d <device-id>   # logs and hot reload
  ```

- **App opens but loads nothing / timeout**: API not running, wrong IP in `config/lan.json`, different Wi-Fi network, firewall blocking 8080, or app started without `--dart-define`/`--dart-define-from-file` (falls back to `10.0.2.2`).
- **Chat or notifications not live**: `WEUNITE_WS_URL` missing or wrong.
- **Posting an image fails**: the API's `CLOUDINARY_URL` needs real credentials.
- **Gradle asks for an NDK**: install the exact version from the error via Android Studio's SDK Manager.
- **Port 8080 busy**: `netstat -ano | findstr :8080` and stop the process, or change `API_HOST_PORT` in `.env`.

## Documentation

- [Mobile App Notes](apps/mobile/README.md)
- [Docker Development Guide](docs/docker.md)
- [Local Development Notes](docs/local-development.md)
- [Java API Local and Docker Runtime Guide](docs/docker-java-localhost.md)
- [Architecture Notes](docs/architecture/)
- [Domain Notes](docs/domains/)

Start with [AGENTS.md](AGENTS.md) for repository-wide operating notes.
