import { describe, expect, it } from "vitest";
import { getInitials } from "./getInitials";

describe("getInitials", () => {
  it("usa a primeira letra do primeiro e do último nome", () => {
    expect(getInitials("Matheus Oliveira Leite")).toBe("ML");
  });

  it("usa as duas primeiras letras de um nome único", () => {
    expect(getInitials("santosfc")).toBe("SA");
  });

  it("ignora espaços extras", () => {
    expect(getInitials("  Ana   Souza  ")).toBe("AS");
  });

  it("devolve vazio sem nome", () => {
    expect(getInitials()).toBe("");
    expect(getInitials("   ")).toBe("");
  });
});
