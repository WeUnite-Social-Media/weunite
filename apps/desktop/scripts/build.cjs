const { spawnSync } = require("node:child_process");
const path = require("node:path");

const repoRoot = path.resolve(__dirname, "../../..");
const webEnvironment = {
  ...process.env,
  WEUNITE_DESKTOP_BUILD: "true",
  VITE_API_URL: "http://127.0.0.1:18080",
  VITE_WS_URL: "http://127.0.0.1:18080/ws",
  VITE_MEDIA_URL: "http://127.0.0.1:18080",
};

function runPnpm(args, env = process.env) {
  const result = spawnSync("pnpm", args, {
    cwd: repoRoot,
    env,
    shell: process.platform === "win32",
    stdio: "inherit",
  });

  if (result.error) {
    throw result.error;
  }

  if (result.status !== 0) {
    process.exit(result.status ?? 1);
  }
}

runPnpm(["--filter", "@weunite/web", "build"], webEnvironment);
runPnpm(["--filter", "@weunite/desktop", "build:windows"]);
