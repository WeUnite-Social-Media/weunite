import { beforeEach, describe, expect, it } from "vitest";
import {
  clearPendingEmail,
  readPendingEmail,
  resolvePendingEmail,
  savePendingEmail,
} from "@/features/auth/lib/pendingEmailSession";

const createStorage = (): Storage => {
  let data: Record<string, string> = {};

  return {
    get length() {
      return Object.keys(data).length;
    },
    clear: () => {
      data = {};
    },
    getItem: (key) => (key in data ? data[key] : null),
    key: (index) => Object.keys(data)[index] ?? null,
    removeItem: (key) => {
      delete data[key];
    },
    setItem: (key, value) => {
      data[key] = String(value);
    },
  };
};

describe("pendingEmailSession", () => {
  let storage: Storage;

  beforeEach(() => {
    storage = createStorage();
  });

  it("guarda e le o e-mail de cada fluxo separadamente", () => {
    savePendingEmail("verify-email", "ana@example.com", storage);
    savePendingEmail("verify-reset-token", "bia@example.com", storage);

    expect(readPendingEmail("verify-email", storage)).toBe("ana@example.com");
    expect(readPendingEmail("verify-reset-token", storage)).toBe(
      "bia@example.com",
    );
  });

  it("limpa so o fluxo pedido", () => {
    savePendingEmail("verify-email", "ana@example.com", storage);
    savePendingEmail("verify-reset-token", "bia@example.com", storage);

    clearPendingEmail("verify-email", storage);

    expect(readPendingEmail("verify-email", storage)).toBeNull();
    expect(readPendingEmail("verify-reset-token", storage)).toBe(
      "bia@example.com",
    );
  });

  it("devolve null sem nada guardado e descarta conteudo corrompido", () => {
    expect(readPendingEmail("verify-email", storage)).toBeNull();

    storage.setItem("weunite:pending-email:verify-email", "{nao e json");
    expect(readPendingEmail("verify-email", storage)).toBeNull();
    expect(storage.length).toBe(0);

    storage.setItem(
      "weunite:pending-email:verify-email",
      JSON.stringify({ email: 7 }),
    );
    expect(readPendingEmail("verify-email", storage)).toBeNull();
  });
});

describe("resolvePendingEmail", () => {
  it("prefere o state do router", () => {
    const storage = createStorage();
    savePendingEmail("verify-email", "velho@example.com", storage);

    expect(
      resolvePendingEmail(
        "verify-email",
        { email: "novo@example.com" },
        storage,
      ),
    ).toBe("novo@example.com");
  });

  it("cai para o sessionStorage sem state valido (refresh, outra aba)", () => {
    const storage = createStorage();
    savePendingEmail("verify-email", "ana@example.com", storage);

    expect(resolvePendingEmail("verify-email", null, storage)).toBe(
      "ana@example.com",
    );
    expect(resolvePendingEmail("verify-email", { email: "" }, storage)).toBe(
      "ana@example.com",
    );
  });

  it("devolve null sem state e sem storage (a tela volta ao inicio do fluxo)", () => {
    expect(
      resolvePendingEmail("verify-email", undefined, createStorage()),
    ).toBeNull();
    expect(
      resolvePendingEmail("verify-reset-token", { foo: 1 }, createStorage()),
    ).toBeNull();
  });
});
