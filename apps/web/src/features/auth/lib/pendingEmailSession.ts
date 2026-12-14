/**
 * The e-mail a verification code was sent to, carried from the screen that asked for the code
 * (sign-up, "forgot password") to the screen where it is typed, without putting it in the URL
 * (browser history, proxy logs and the Referer header would keep it).
 *
 * The router `state` is the primary channel; `sessionStorage` is the fallback for a refresh or a
 * duplicated tab. One entry per flow, cleared when the flow ends.
 */
export type PendingEmailFlow = "verify-email" | "verify-reset-token";

const keyFor = (flow: PendingEmailFlow) => `weunite:pending-email:${flow}`;

const defaultStorage = (): Storage | null =>
  typeof window === "undefined" ? null : window.sessionStorage;

const isEmail = (value: unknown): value is string =>
  typeof value === "string" && value.trim() !== "";

export const savePendingEmail = (
  flow: PendingEmailFlow,
  email: string,
  storage: Storage | null = defaultStorage(),
) => {
  storage?.setItem(keyFor(flow), JSON.stringify({ email }));
};

export const readPendingEmail = (
  flow: PendingEmailFlow,
  storage: Storage | null = defaultStorage(),
): string | null => {
  const raw = storage?.getItem(keyFor(flow));
  if (!raw) {
    return null;
  }

  try {
    const parsed = JSON.parse(raw) as { email?: unknown } | null;
    if (isEmail(parsed?.email)) {
      return parsed.email;
    }
  } catch {
    // fall through: corrupted content is discarded below
  }

  storage?.removeItem(keyFor(flow));
  return null;
};

export const clearPendingEmail = (
  flow: PendingEmailFlow,
  storage: Storage | null = defaultStorage(),
) => {
  storage?.removeItem(keyFor(flow));
};

/** The router state `{ email }` when valid, otherwise what sessionStorage still holds. */
export const resolvePendingEmail = (
  flow: PendingEmailFlow,
  routerState: unknown,
  storage: Storage | null = defaultStorage(),
): string | null => {
  const email = (routerState as { email?: unknown } | null | undefined)?.email;
  if (isEmail(email)) {
    return email;
  }

  return readPendingEmail(flow, storage);
};
