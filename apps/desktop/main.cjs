const { spawn } = require("node:child_process");
const crypto = require("node:crypto");
const fs = require("node:fs");
const http = require("node:http");
const path = require("node:path");
const { app, BrowserWindow, dialog } = require("electron");

const API_PORT = 18080;
const WEB_PORT = 18081;
const STARTUP_TIMEOUT_MS = 15 * 60 * 1000;
const API_TIMEOUT_MS = 5 * 60 * 1000;
const API_URL = `http://127.0.0.1:${API_PORT}`;
const WEB_URL = `http://127.0.0.1:${WEB_PORT}`;
const PROJECT_NAME = `weunite-desktop-${crypto
  .createHash("sha256")
  .update(app.getPath("userData"))
  .digest("hex")
  .slice(0, 8)}`;

let mainWindow;
let staticServer;
let envFilePath;
let composeMayBeRunning = false;
let allowQuit = false;
let shutdownRequested = false;
let shutdownPromise;
let startupPromise;
let activeChild;

app.setAppUserModelId("com.weunite.desktop");
const hasSingleInstanceLock = app.requestSingleInstanceLock();

function applicationPaths() {
  if (app.isPackaged) {
    return {
      compose: path.join(process.resourcesPath, "compose.desktop.yml"),
      api: path.join(process.resourcesPath, "api"),
      web: path.join(process.resourcesPath, "web"),
      icon: path.join(process.resourcesPath, "WeUP.ico"),
    };
  }

  const repoRoot = path.resolve(__dirname, "../..");
  return {
    compose: path.join(repoRoot, "infra", "docker", "compose.desktop.yml"),
    api: path.join(repoRoot, "apps", "api"),
    web: path.join(repoRoot, "apps", "web", "dist"),
    icon: path.join(repoRoot, "apps", "web", "public", "WeUP.ico"),
  };
}

function isRegularFile(filePath) {
  try {
    return fs.lstatSync(filePath).isFile();
  } catch {
    return false;
  }
}

function findEnvFile() {
  const configPath = path.join(app.getPath("userData"), "config.json");

  if (isRegularFile(configPath)) {
    try {
      const savedPath = JSON.parse(fs.readFileSync(configPath, "utf8")).envFile;
      if (typeof savedPath === "string" && isRegularFile(savedPath)) {
        return savedPath;
      }
    } catch {
      // Re-discover the local configuration if the non-secret path record is invalid.
    }
  }

  const startingPaths = [
    __dirname,
    path.dirname(process.execPath),
    process.cwd(),
  ];

  for (const startingPath of startingPaths) {
    let directory = path.resolve(startingPath);
    while (true) {
      const candidate = path.join(directory, ".env");
      if (isRegularFile(candidate)) {
        return candidate;
      }

      const parent = path.dirname(directory);
      if (parent === directory) {
        break;
      }
      directory = parent;
    }
  }

  return undefined;
}

function saveEnvFilePath(filePath) {
  const configPath = path.join(app.getPath("userData"), "config.json");
  fs.mkdirSync(path.dirname(configPath), { recursive: true });
  fs.writeFileSync(configPath, JSON.stringify({ envFile: filePath }), {
    encoding: "utf8",
    mode: 0o600,
  });
}

async function selectEnvFile() {
  const result = await dialog.showOpenDialog(mainWindow, {
    title: "Selecione o arquivo .env local do WeUnite",
    properties: ["openFile"],
    message:
      "O arquivo .env não será incluído no executável nem enviado para a internet.",
  });

  if (result.canceled || result.filePaths.length === 0) {
    return undefined;
  }

  const selectedPath = result.filePaths[0];
  if (
    path.basename(selectedPath).toLowerCase() !== ".env" ||
    !isRegularFile(selectedPath)
  ) {
    throw new Error("Selecione um arquivo regular chamado .env.");
  }

  saveEnvFilePath(selectedPath);
  return selectedPath;
}

function setLoadingScreen() {
  const html = `<!doctype html>
    <html lang="pt-BR">
      <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <title>WeUnite</title>
        <style>
          body { align-items: center; background: #10131b; color: #fff; display: flex;
            font: 16px system-ui, sans-serif; justify-content: center; min-height: 100vh;
            margin: 0; text-align: center; }
          main { max-width: 440px; padding: 32px; }
          h1 { font-size: 32px; margin-bottom: 12px; }
          p { color: #c4c8d4; line-height: 1.6; }
        </style>
      </head>
      <body><main><h1>WeUnite</h1>
        <p>Iniciando os serviços locais. Na primeira execução, o Docker pode precisar
        baixar e preparar os componentes; isso pode levar alguns minutos.</p>
      </main></body>
    </html>`;

  return mainWindow.loadURL(
    `data:text/html;charset=utf-8,${encodeURIComponent(html)}`,
  );
}

function runCommand(command, args, { env, timeoutMs = 15000 } = {}) {
  return new Promise((resolve, reject) => {
    const child = spawn(command, args, {
      cwd: app.getPath("userData"),
      env,
      windowsHide: true,
      stdio: "ignore",
    });
    activeChild = child;

    let settled = false;
    const finish = (error) => {
      if (settled) {
        return;
      }
      settled = true;
      clearTimeout(timer);
      if (activeChild === child) {
        activeChild = undefined;
      }
      if (error) {
        reject(error);
      } else {
        resolve();
      }
    };

    const timer = setTimeout(() => {
      child.kill();
      finish(new Error("The command timed out."));
    }, timeoutMs);

    child.once("error", () =>
      finish(new Error("The required command is unavailable.")),
    );
    child.once("close", (code) => {
      if (code === 0) {
        finish();
      } else {
        finish(new Error("The command did not complete successfully."));
      }
    });
  });
}

function startDockerDesktop() {
  const candidates = [
    path.join(
      process.env.ProgramFiles || "C:\\Program Files",
      "Docker",
      "Docker",
      "Docker Desktop.exe",
    ),
    path.join(
      process.env.LOCALAPPDATA || "",
      "Programs",
      "Docker",
      "Docker",
      "Docker Desktop.exe",
    ),
  ];
  const executable = candidates.find(isRegularFile);

  if (!executable) {
    throw new Error("Docker Desktop was not found.");
  }

  return new Promise((resolve, reject) => {
    const child = spawn(executable, [], {
      detached: true,
      stdio: "ignore",
      windowsHide: true,
    });

    child.once("error", () => {
      reject(new Error("Não foi possível iniciar o Docker Desktop."));
    });
    child.once("spawn", () => {
      child.unref();
      resolve();
    });
  });
}

function delay(milliseconds) {
  return new Promise((resolve) => setTimeout(resolve, milliseconds));
}

async function ensureDockerIsReady() {
  try {
    await runCommand("docker", ["info"]);
    return;
  } catch {
    await startDockerDesktop();
  }

  const deadline = Date.now() + 2 * 60 * 1000;
  while (Date.now() < deadline) {
    await delay(3000);
    try {
      await runCommand("docker", ["info"]);
      return;
    } catch {
      // Docker Desktop can take a while to start its engine.
    }
  }

  throw new Error(
    "O Docker Desktop não iniciou. Abra o Docker Desktop e tente novamente.",
  );
}

function dockerEnvironment(paths) {
  return {
    ...process.env,
    WEUNITE_API_CONTEXT: paths.api.replace(/\\/g, "/"),
    WEUNITE_ENV_FILE: envFilePath.replace(/\\/g, "/"),
  };
}

async function startLocalServices(paths) {
  const env = dockerEnvironment(paths);
  const commonArgs = [
    "compose",
    "--project-name",
    PROJECT_NAME,
    "--env-file",
    envFilePath,
    "--file",
    paths.compose,
  ];

  composeMayBeRunning = true;
  await runCommand("docker", [...commonArgs, "up", "--build", "--detach"], {
    env,
    timeoutMs: STARTUP_TIMEOUT_MS,
  });
}

function waitForApi(timeoutMs = API_TIMEOUT_MS) {
  const deadline = Date.now() + timeoutMs;

  return new Promise((resolve, reject) => {
    const poll = () => {
      let completed = false;
      const retry = () => {
        if (completed) {
          return;
        }
        completed = true;
        if (Date.now() >= deadline) {
          reject(new Error("A API local não ficou pronta."));
          return;
        }
        setTimeout(poll, 2000);
      };

      const request = http.get(`${API_URL}/actuator/health`, (response) => {
        response.resume();
        if (response.statusCode === 200) {
          completed = true;
          resolve();
          return;
        }
        retry();
      });

      request.setTimeout(3000, () => request.destroy());
      request.once("error", retry);
    };

    poll();
  });
}

function contentType(filePath) {
  return (
    {
      ".css": "text/css; charset=utf-8",
      ".html": "text/html; charset=utf-8",
      ".ico": "image/x-icon",
      ".jpeg": "image/jpeg",
      ".jpg": "image/jpeg",
      ".js": "text/javascript; charset=utf-8",
      ".json": "application/json; charset=utf-8",
      ".png": "image/png",
      ".svg": "image/svg+xml",
      ".webp": "image/webp",
      ".woff": "font/woff",
      ".woff2": "font/woff2",
    }[path.extname(filePath).toLowerCase()] || "application/octet-stream"
  );
}

function sendNotFound(response) {
  response.writeHead(404, { "Content-Type": "text/plain; charset=utf-8" });
  response.end("Not found");
}

function startStaticServer(webRoot) {
  return new Promise((resolve, reject) => {
    const root = path.resolve(webRoot);
    const indexPath = path.join(root, "index.html");

    if (!isRegularFile(indexPath)) {
      reject(
        new Error("Os arquivos da interface desktop não foram encontrados."),
      );
      return;
    }

    const server = http.createServer((request, response) => {
      if (request.headers.host !== `127.0.0.1:${WEB_PORT}`) {
        response.writeHead(403);
        response.end();
        return;
      }

      if (request.method !== "GET" && request.method !== "HEAD") {
        response.writeHead(405, { Allow: "GET, HEAD" });
        response.end();
        return;
      }

      let pathname;
      try {
        pathname = decodeURIComponent(new URL(request.url, WEB_URL).pathname);
      } catch {
        sendNotFound(response);
        return;
      }

      const requestedPath = path.resolve(root, `.${pathname}`);
      const relativePath = path.relative(root, requestedPath);
      if (relativePath.startsWith("..") || path.isAbsolute(relativePath)) {
        sendNotFound(response);
        return;
      }

      let filePath = requestedPath;
      if (!isRegularFile(filePath)) {
        if (path.extname(filePath)) {
          sendNotFound(response);
          return;
        }
        filePath = indexPath;
      }

      response.setHeader("Content-Type", contentType(filePath));
      response.setHeader("X-Content-Type-Options", "nosniff");
      response.setHeader("Referrer-Policy", "strict-origin-when-cross-origin");
      response.setHeader("X-Frame-Options", "DENY");
      response.setHeader(
        "Permissions-Policy",
        "camera=(), microphone=(), geolocation=()",
      );
      response.setHeader(
        "Content-Security-Policy",
        "default-src 'self'; script-src 'self'; style-src 'self' 'unsafe-inline'; " +
          `img-src 'self' data: blob: https: ${API_URL}; media-src 'self' blob: https: ${API_URL}; ` +
          "font-src 'self' data: https:; connect-src 'self' " +
          `${API_URL} ws://127.0.0.1:${API_PORT} https: wss:; ` +
          "object-src 'none'; base-uri 'self'; frame-ancestors 'none'; form-action 'self' https:",
      );
      if (path.basename(filePath) === "index.html") {
        response.setHeader("Cache-Control", "no-store");
      }

      if (request.method === "HEAD") {
        response.end();
        return;
      }

      const stream = fs.createReadStream(filePath);
      stream.once("error", () => {
        if (!response.headersSent) {
          sendNotFound(response);
        } else {
          response.destroy();
        }
      });
      stream.pipe(response);
    });

    server.once("error", () =>
      reject(new Error("A porta local da interface já está em uso.")),
    );
    server.listen(WEB_PORT, "127.0.0.1", () => {
      staticServer = server;
      resolve();
    });
  });
}

function createMainWindow() {
  const { icon } = applicationPaths();
  mainWindow = new BrowserWindow({
    width: 1280,
    height: 820,
    minWidth: 900,
    minHeight: 640,
    show: false,
    autoHideMenuBar: true,
    title: "WeUnite",
    icon,
    webPreferences: {
      allowRunningInsecureContent: false,
      contextIsolation: true,
      devTools: false,
      nodeIntegration: false,
      sandbox: true,
      webSecurity: true,
    },
  });

  mainWindow.webContents.setWindowOpenHandler(() => ({ action: "deny" }));
  mainWindow.webContents.on("will-navigate", (event, url) => {
    if (!url.startsWith(`${WEB_URL}/`) && !url.startsWith("data:text/html")) {
      event.preventDefault();
    }
  });
  mainWindow.webContents.on("will-redirect", (event, url) => {
    if (!url.startsWith(`${WEB_URL}/`)) {
      event.preventDefault();
    }
  });
  mainWindow.once("ready-to-show", () => mainWindow.show());

  return setLoadingScreen();
}

async function stopLocalServices() {
  if (staticServer) {
    await new Promise((resolve) => staticServer.close(resolve));
    staticServer = undefined;
  }

  if (!composeMayBeRunning || !envFilePath) {
    return;
  }

  const paths = applicationPaths();
  const env = dockerEnvironment(paths);
  await runCommand(
    "docker",
    [
      "compose",
      "--project-name",
      PROJECT_NAME,
      "--env-file",
      envFilePath,
      "--file",
      paths.compose,
      "down",
    ],
    { env, timeoutMs: 120000 },
  );
  composeMayBeRunning = false;
}

app.on("second-instance", () => {
  if (mainWindow) {
    if (mainWindow.isMinimized()) {
      mainWindow.restore();
    }
    mainWindow.focus();
  }
});

app.on("before-quit", (event) => {
  if (allowQuit) {
    return;
  }

  event.preventDefault();
  shutdownRequested = true;
  if (activeChild) {
    activeChild.kill();
  }
  if (shutdownPromise) {
    return;
  }

  shutdownPromise = Promise.resolve(startupPromise)
    .catch(() => {})
    .then(() => stopLocalServices())
    .catch(() => {
      dialog.showErrorBox(
        "WeUnite",
        "Não foi possível parar todos os serviços locais. Verifique o Docker Desktop.",
      );
    })
    .finally(() => {
      allowQuit = true;
      app.quit();
    });
});

app.whenReady().then(async () => {
  if (!hasSingleInstanceLock) {
    app.quit();
    return;
  }

  startupPromise = (async () => {
    await createMainWindow();
    const paths = applicationPaths();
    envFilePath = findEnvFile();
    if (!envFilePath) {
      envFilePath = await selectEnvFile();
    }
    if (!envFilePath) {
      return;
    }

    if (shutdownRequested) {
      return;
    }
    saveEnvFilePath(envFilePath);
    await ensureDockerIsReady();
    if (shutdownRequested) {
      return;
    }
    await startLocalServices(paths);
    if (shutdownRequested) {
      return;
    }
    await waitForApi();
    if (shutdownRequested) {
      return;
    }
    await startStaticServer(paths.web);
    await mainWindow.loadURL(WEB_URL);
  })();

  startupPromise.catch((error) => {
    if (shutdownRequested) {
      return;
    }
    const message =
      error && typeof error.message === "string"
        ? error.message
        : "Não foi possível iniciar o WeUnite local.";
    dialog.showErrorBox(
      "Não foi possível iniciar o WeUnite",
      `${message}\n\nConfirme que o Docker Desktop está funcionando e que o arquivo .env está configurado. Nenhum segredo é exibido nesta mensagem.`,
    );
    app.quit();
  });
});

app.on("window-all-closed", () => {
  app.quit();
});
