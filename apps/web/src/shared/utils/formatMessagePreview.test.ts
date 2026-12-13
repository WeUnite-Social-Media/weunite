import { describe, expect, it } from "vitest";
import { formatMessagePreview } from "./formatMessagePreview";

describe("formatMessagePreview", () => {
  it("mostra o texto da mensagem", () => {
    expect(formatMessagePreview("Bora treinar amanhã?")).toBe(
      "Bora treinar amanhã?",
    );
  });

  it("mostra Foto para imagem enviada", () => {
    expect(formatMessagePreview("/uploads/chat/abc.JPG")).toBe("📷 Foto");
    expect(
      formatMessagePreview("https://res.cloudinary.com/x/image/upload/a.webp"),
    ).toBe("📷 Foto");
  });

  it("mostra Arquivo para outros anexos", () => {
    expect(formatMessagePreview("/uploads/chat/contrato.pdf")).toBe("Arquivo");
  });

  it("avisa quando não há mensagem", () => {
    expect(formatMessagePreview("")).toBe("Sem mensagens");
  });
});
