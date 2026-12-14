import { beforeEach, describe, expect, it } from "vitest";
import {
  clearPasswordResetSession,
  readPasswordResetSession,
  resolvePasswordResetSession,
  savePasswordResetSession,
} from "@/features/auth/lib/passwordResetSession";

/** In-memory Storage, because the test environment is node (no sessionStorage). */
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

describe("passwordResetSession", () => {
  let storage: Storage;

  beforeEach(() => {
    storage = createStorage();
  });

  it("guarda e le o e-mail e o codigo", () => {
    savePasswordResetSession(
      { email: "ana@example.com", code: "123456" },
      storage,
    );

    expect(readPasswordResetSession(storage)).toEqual({
      email: "ana@example.com",
      code: "123456",
    });
  });

  it("devolve null quando nao ha nada guardado", () => {
    expect(readPasswordResetSession(storage)).toBeNull();
  });

  it("limpa os dados ao concluir ou sair", () => {
    savePasswordResetSession(
      { email: "ana@example.com", code: "123456" },
      storage,
    );

    clearPasswordResetSession(storage);

    expect(readPasswordResetSession(storage)).toBeNull();
    expect(storage.length).toBe(0);
  });

  it("ignora conteudo corrompido ou incompleto e o remove", () => {
    storage.setItem("weunite:password-reset", "{nao e json");
    expect(readPasswordResetSession(storage)).toBeNull();

    storage.setItem(
      "weunite:password-reset",
      JSON.stringify({ email: "a@b.c" }),
    );
    expect(readPasswordResetSession(storage)).toBeNull();
    expect(storage.length).toBe(0);
  });

  it("rejeita codigo que nao tem 6 digitos", () => {
    storage.setItem(
      "weunite:password-reset",
      JSON.stringify({ email: "ana@example.com", code: "12" }),
    );

    expect(readPasswordResetSession(storage)).toBeNull();
  });
});

describe("resolvePasswordResetSession", () => {
  it("prefere o state do router quando ele e valido", () => {
    const storage = createStorage();
    savePasswordResetSession(
      { email: "velho@example.com", code: "000000" },
      storage,
    );

    expect(
      resolvePasswordResetSession(
        { email: "novo@example.com", code: "654321" },
        storage,
      ),
    ).toEqual({ email: "novo@example.com", code: "654321" });
  });

  it("cai para o sessionStorage (refresh, outra aba) sem state", () => {
    const storage = createStorage();
    savePasswordResetSession(
      { email: "ana@example.com", code: "123456" },
      storage,
    );

    expect(resolvePasswordResetSession(null, storage)).toEqual({
      email: "ana@example.com",
      code: "123456",
    });
    expect(resolvePasswordResetSession(undefined, storage)).not.toBeNull();
  });

  it("ignora state de formato errado e usa o storage", () => {
    const storage = createStorage();
    savePasswordResetSession(
      { email: "ana@example.com", code: "123456" },
      storage,
    );

    expect(
      resolvePasswordResetSession({ email: 42, code: "123456" }, storage),
    ).toEqual({ email: "ana@example.com", code: "123456" });
  });

  it("devolve null sem state e sem storage (a tela volta ao inicio da recuperacao)", () => {
    expect(resolvePasswordResetSession(null, createStorage())).toBeNull();
    expect(
      resolvePasswordResetSession({ foo: "bar" }, createStorage()),
    ).toBeNull();
  });
});
