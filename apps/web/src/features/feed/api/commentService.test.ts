import { beforeEach, describe, expect, it, vi } from "vitest";
import { instance as axios } from "@/shared/api/http";
import { createCommentRequest } from "@/features/feed/api/commentService";

describe("createCommentRequest", () => {
  beforeEach(() => {
    vi.restoreAllMocks();
  });

  it("envia apenas { text } no corpo e Content-Type na config do axios", async () => {
    const postSpy = vi.spyOn(axios, "post").mockResolvedValueOnce({
      data: { message: "Comentário criado com sucesso!" },
    });

    const result = await createCommentRequest(
      { text: "Bom treino!", image: "" },
      7,
      42,
    );

    expect(result.success).toBe(true);
    expect(postSpy).toHaveBeenCalledWith(
      "/comment/create?userId=7&postId=42",
      { text: "Bom treino!" },
      {
        headers: {
          "Content-Type": "application/json",
        },
      },
    );
  });

  it("retorna erro amigavel em string mesmo quando response.data e undefined", async () => {
    vi.spyOn(axios, "post").mockRejectedValueOnce({
      response: { status: 502, data: undefined },
    });

    const result = await createCommentRequest({ text: "Oi", image: "" }, 7, 42);

    expect(result.success).toBe(false);
    expect(result.message).toBeNull();
    expect(result.error).toBe("Erro ao criar comentário");
  });

  it("propaga a mensagem de erro da API no campo error", async () => {
    vi.spyOn(axios, "post").mockRejectedValueOnce({
      response: {
        status: 400,
        data: { message: "Comentário excede o limite de caracteres" },
      },
    });

    const result = await createCommentRequest({ text: "x", image: "" }, 7, 42);

    expect(result.success).toBe(false);
    expect(result.message).toBeNull();
    expect(result.error).toBe("Comentário excede o limite de caracteres");
  });
});
