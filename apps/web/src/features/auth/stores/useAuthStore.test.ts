import { beforeEach, describe, expect, it } from "vitest";
import { queryClient } from "@/app/queryClient";
import { useAuthStore } from "@/features/auth/stores/useAuthStore";

describe("useAuthStore.logout", () => {
  beforeEach(() => {
    queryClient.clear();
    useAuthStore.setState({
      user: {
        id: "1",
        name: "Alice",
        username: "alice",
        email: "alice@weunite.com",
        role: "athlete",
      },
      jwt: "jwt-token-alice",
      isAuthenticated: true,
      loading: false,
      error: null,
      message: null,
    });
  });

  it("limpa o cache do React Query ao fazer logout para evitar vazamento entre sessoes", () => {
    queryClient.setQueryData(["posts"], [{ id: "10", text: "Post da Alice" }]);
    queryClient.setQueryData(["opportunities"], [{ id: "20", title: "Vaga" }]);

    useAuthStore.getState().logout();

    expect(useAuthStore.getState().isAuthenticated).toBe(false);
    expect(useAuthStore.getState().user).toBeNull();
    expect(useAuthStore.getState().jwt).toBeNull();
    expect(queryClient.getQueryData(["posts"])).toBeUndefined();
    expect(queryClient.getQueryData(["opportunities"])).toBeUndefined();
  });
});
