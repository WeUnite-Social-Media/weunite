import {
  afterEach,
  beforeEach,
  describe,
  expect,
  it,
  vi,
  type Mock,
} from "vitest";
import {
  AxiosError,
  AxiosHeaders,
  type InternalAxiosRequestConfig,
} from "axios";
import { instance, resetUnauthorizedHandling } from "@/shared/api/http";
import {
  clearExpiredSessionOnRehydrate,
  useAuthStore,
} from "@/features/auth/stores/useAuthStore";
import { isJwtExpired } from "@/features/auth/lib/jwt";

const makeJwt = (expSeconds: number) => {
  const header = Buffer.from(JSON.stringify({ alg: "HS256" })).toString(
    "base64url",
  );
  const payload = Buffer.from(JSON.stringify({ exp: expSeconds })).toString(
    "base64url",
  );
  return `${header}.${payload}.sig`;
};

const makeAxiosError = (status: number, url: string) => {
  const config: InternalAxiosRequestConfig = {
    url,
    headers: new AxiosHeaders(),
  };
  return new AxiosError("Request failed", String(status), config, undefined, {
    status,
    statusText: String(status),
    headers: {},
    config,
    data: { message: "error" },
  });
};

describe("HTTP response interceptor e sessao", () => {
  let locationHrefSetter: Mock<(value: string) => void>;
  let currentPathname: string;
  let originalWindow: unknown;

  beforeEach(() => {
    resetUnauthorizedHandling();
    currentPathname = "/home";
    locationHrefSetter = vi.fn<(value: string) => void>();
    originalWindow = globalThis.window;

    Object.defineProperty(globalThis, "window", {
      configurable: true,
      writable: true,
      value: {
        location: {
          get pathname() {
            return currentPathname;
          },
          get href() {
            return `http://localhost:3000${currentPathname}`;
          },
          set href(value: string) {
            locationHrefSetter(value);
          },
        },
      },
    });

    useAuthStore.setState({
      user: {
        id: "1",
        name: "Alice",
        username: "alice",
        email: "alice@weunite.com",
        role: "athlete",
      },
      jwt: makeJwt(Math.floor(Date.now() / 1000) + 3600),
      isAuthenticated: true,
      loading: false,
      error: null,
      message: null,
    });
  });

  afterEach(() => {
    Object.defineProperty(globalThis, "window", {
      configurable: true,
      writable: true,
      value: originalWindow,
    });
    vi.restoreAllMocks();
    // Vitest 4: restoreAllMocks nao zera o historico de chamadas dos spies.
    vi.clearAllMocks();
  });

  const runResponseRejected = (error: AxiosError) => {
    const handlers = (
      instance.interceptors.response as unknown as {
        handlers: Array<{ rejected?: (err: unknown) => Promise<never> }>;
      }
    ).handlers;
    const rejected = handlers[0]?.rejected;
    if (!rejected) {
      throw new Error("Response interceptor rejected handler not found");
    }
    return rejected(error);
  };

  it("401 em varias requests simultaneas faz logout e redireciona uma unica vez", async () => {
    const logoutSpy = vi.spyOn(useAuthStore.getState(), "logout");
    useAuthStore.setState({ logout: logoutSpy as unknown as () => void });

    await Promise.allSettled([
      runResponseRejected(makeAxiosError(401, "/posts/get")),
      runResponseRejected(makeAxiosError(401, "/notifications/1")),
      runResponseRejected(makeAxiosError(401, "/opportunities/get")),
    ]);

    expect(logoutSpy).toHaveBeenCalledTimes(1);
    expect(locationHrefSetter).toHaveBeenCalledTimes(1);
    expect(locationHrefSetter).toHaveBeenCalledWith("/auth/login");
  });

  it("401 ja estando em /auth/login nao gera loop de redirect", async () => {
    currentPathname = "/auth/login";

    await expect(
      runResponseRejected(makeAxiosError(401, "/posts/get")),
    ).rejects.toBeInstanceOf(AxiosError);

    expect(locationHrefSetter).not.toHaveBeenCalled();
  });

  it("401 em /auth/login nao desloga nem redireciona", async () => {
    const logoutSpy = vi.spyOn(useAuthStore.getState(), "logout");

    await expect(
      runResponseRejected(makeAxiosError(401, "/auth/login")),
    ).rejects.toBeInstanceOf(AxiosError);

    expect(logoutSpy).not.toHaveBeenCalled();
    expect(useAuthStore.getState().isAuthenticated).toBe(true);
    expect(locationHrefSetter).not.toHaveBeenCalled();
  });

  it("403 (ex.: conta privada) nao desloga nem redireciona", async () => {
    const logoutSpy = vi.spyOn(useAuthStore.getState(), "logout");

    await expect(
      runResponseRejected(makeAxiosError(403, "/user/username/privado")),
    ).rejects.toBeInstanceOf(AxiosError);

    expect(logoutSpy).not.toHaveBeenCalled();
    expect(useAuthStore.getState().isAuthenticated).toBe(true);
    expect(locationHrefSetter).not.toHaveBeenCalled();
  });

  it("detecta token expirado no carregamento da pagina e encerra sessao ao reidratar", () => {
    const now = Date.now();
    const expiredJwt = makeJwt(Math.floor(now / 1000) - 60);
    const validJwt = makeJwt(Math.floor(now / 1000) + 3600);

    expect(isJwtExpired(expiredJwt, now)).toBe(true);
    expect(isJwtExpired(validJwt, now)).toBe(false);
    expect(isJwtExpired(null, now)).toBe(false);

    useAuthStore.setState({
      jwt: expiredJwt,
      isAuthenticated: true,
    });
    clearExpiredSessionOnRehydrate(useAuthStore.getState());

    expect(useAuthStore.getState().isAuthenticated).toBe(false);
    expect(useAuthStore.getState().jwt).toBeNull();
    expect(useAuthStore.getState().user).toBeNull();
  });
});
