/**
 * The e-mail and the 6-digit code of an ongoing password reset, carried from the "enter the code"
 * screen to the "new password" screen without putting them in the URL (browser history, proxy
 * logs and the Referer header would keep them).
 *
 * The router `state` is the primary channel; `sessionStorage` is the fallback for a refresh or a
 * duplicated tab. It lives only for the tab's session and is cleared when the reset ends.
 */
export interface PasswordResetSession {
  email: string;
  code: string;
}

const STORAGE_KEY = "weunite:password-reset";
const CODE_PATTERN = /^\d{6}$/;

const defaultStorage = (): Storage | null =>
  typeof window === "undefined" ? null : window.sessionStorage;

const isPasswordResetSession = (
  value: unknown,
): value is PasswordResetSession => {
  if (typeof value !== "object" || value === null) {
    return false;
  }

  const { email, code } = value as Record<string, unknown>;

  return (
    typeof email === "string" &&
    email.trim() !== "" &&
    typeof code === "string" &&
    CODE_PATTERN.test(code)
  );
};

export const savePasswordResetSession = (
  session: PasswordResetSession,
  storage: Storage | null = defaultStorage(),
) => {
  storage?.setItem(STORAGE_KEY, JSON.stringify(session));
};

export const readPasswordResetSession = (
  storage: Storage | null = defaultStorage(),
): PasswordResetSession | null => {
  const raw = storage?.getItem(STORAGE_KEY);
  if (!raw) {
    return null;
  }

  try {
    const parsed: unknown = JSON.parse(raw);
    if (isPasswordResetSession(parsed)) {
      return { email: parsed.email, code: parsed.code };
    }
  } catch {
    // fall through: corrupted content is discarded below
  }

  storage?.removeItem(STORAGE_KEY);
  return null;
};

export const clearPasswordResetSession = (
  storage: Storage | null = defaultStorage(),
) => {
  storage?.removeItem(STORAGE_KEY);
};

/** The router state when it is valid, otherwise whatever sessionStorage still holds. */
export const resolvePasswordResetSession = (
  routerState: unknown,
  storage: Storage | null = defaultStorage(),
): PasswordResetSession | null => {
  if (isPasswordResetSession(routerState)) {
    return { email: routerState.email, code: routerState.code };
  }

  return readPasswordResetSession(storage);
};
