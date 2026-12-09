# WeUnite Desktop (Windows)

The Windows portable executable runs the existing web interface in an Electron
window and starts the API and PostgreSQL locally through Docker Desktop. The
normal web development mode remains available through `pnpm dev`.

## Download

Download `WeUnite-1.0.1-Windows.exe` from the
[latest GitHub Release](https://github.com/WeUnite-Social-Media/weunite/releases/latest).
To verify the downloaded file in PowerShell, run:

```powershell
Get-FileHash .\WeUnite-1.0.1-Windows.exe -Algorithm SHA256
```

The expected SHA-256 is
`73cb72ddc5ee727703beb04f5f8d56dc3ce3b1c9c12ee080e815f0e7e7b30f13`.

## Build

From the repository root, run:

```powershell
pnpm install
pnpm desktop:build
```

The executable is written to `apps/desktop/release/WeUnite-1.0.1-Windows.exe`.
It is a portable, unsigned executable; Windows may show its standard
publisher-warning because code-signing certificates are not configured.

## Run

Open `apps/desktop/release/WeUnite-1.0.1-Windows.exe` from File Explorer. The app
opens in its own window; it uses loopback URLs internally and does not open a
browser tab. Close the window to stop the local API and database containers.

## First launch

- Docker Desktop and Docker Compose must be installed. The app attempts to start
  Docker Desktop if its engine is stopped.
- Select the repository's `.env` file if the app cannot discover it. The file is
  used at runtime and is not included in the executable or copied by the app.
- The first launch builds the API image and downloads the PostgreSQL image; an
  internet connection is needed for this initial setup. Allow up to 20 minutes
  after the Docker engine is ready; subsequent starts should be faster.
- Email verification and image uploads need working SMTP and Cloudinary values
  in `.env`. Without them, those external-dependent features will not work.

The API and desktop window's internal web server bind only to `127.0.0.1`
(ports 18080 and 18081). PostgreSQL has no published host port. Database data is
kept in a Docker volume and is preserved when the app closes.

The executable contains no `.env` or application secrets. It reads the selected
configuration locally when starting the containers. The app window does not
open a browser tab; localhost is used only for loopback communication between
the desktop window and the local services.
