export const isJwtExpired = (
  jwt: string | null | undefined,
  nowMs: number = Date.now(),
): boolean => {
  if (!jwt) {
    return false;
  }

  const parts = jwt.split(".");
  if (parts.length !== 3) {
    return false;
  }

  try {
    const base64 = parts[1].replace(/-/g, "+").replace(/_/g, "/");
    const padded = base64.padEnd(Math.ceil(base64.length / 4) * 4, "=");
    const decoded =
      typeof atob === "function"
        ? atob(padded)
        : Buffer.from(padded, "base64").toString("utf8");
    const payload = JSON.parse(decoded) as { exp?: unknown };

    if (typeof payload.exp !== "number") {
      return false;
    }

    return payload.exp * 1000 <= nowMs;
  } catch {
    return false;
  }
};
