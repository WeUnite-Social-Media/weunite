import { useAuthStore } from "@/features/auth/stores/useAuthStore";
import axios, { type AxiosError, type InternalAxiosRequestConfig } from "axios";

const resolveApiBaseUrl = () => {
  const configuredApiUrl = import.meta.env.VITE_API_URL?.trim();

  if (!configuredApiUrl || configuredApiUrl === "/api") {
    return "/api";
  }

  const normalizedApiUrl = configuredApiUrl.replace(/\/$/, "");

  if (normalizedApiUrl.endsWith("/api")) {
    return normalizedApiUrl;
  }

  return `${normalizedApiUrl}/api`;
};

const apiBaseUrl = resolveApiBaseUrl();

export const resolveApiHealthUrl = () => {
  const configuredApiUrl = import.meta.env.VITE_API_URL?.trim();

  if (!configuredApiUrl || configuredApiUrl === "/api") {
    return "/actuator/health";
  }

  const normalizedApiUrl = configuredApiUrl.replace(/\/$/, "");
  const apiRootUrl = normalizedApiUrl.endsWith("/api")
    ? normalizedApiUrl.slice(0, -4)
    : normalizedApiUrl;

  return `${apiRootUrl}/actuator/health`;
};

export const instance = axios.create({
  baseURL: apiBaseUrl,
});

let isHandlingUnauthorized = false;

export const resetUnauthorizedHandling = () => {
  isHandlingUnauthorized = false;
};

// Interceptor para adicionar o token JWT em todas as requisições
instance.interceptors.request.use((config) => {
  const jwt = useAuthStore.getState().jwt;
  if (jwt) {
    isHandlingUnauthorized = false;
    config.headers.Authorization = `Bearer ${jwt}`;
  }
  return config;
});

// Interceptor para lidar com token expirado (401) uma única vez
instance.interceptors.response.use(
  (response) => response,
  async (error: AxiosError) => {
    const originalRequest = error.config as
      | (InternalAxiosRequestConfig & { _retry?: boolean })
      | undefined;

    if (
      error.response?.status === 401 &&
      !originalRequest?._retry &&
      !originalRequest?.url?.includes("/auth/login")
    ) {
      const { isAuthenticated, jwt, logout } = useAuthStore.getState();
      const hasActiveSession = Boolean(isAuthenticated || jwt);

      if (hasActiveSession && !isHandlingUnauthorized) {
        isHandlingUnauthorized = true;
        logout();

        if (
          typeof window !== "undefined" &&
          window.location.pathname !== "/auth/login"
        ) {
          window.location.href = "/auth/login";
        }
      }
    }

    return Promise.reject(error);
  },
);
