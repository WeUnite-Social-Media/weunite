import { describe, expect, it } from "vitest";
import { calculateTrend } from "./adminUtils";

describe("calculateTrend", () => {
  it("calcula a variação percentual", () => {
    expect(calculateTrend(150, 100)).toBe(50);
    expect(calculateTrend(50, 100)).toBe(-50);
  });

  it("devolve 0 quando não há valor anterior", () => {
    expect(calculateTrend(10, 0)).toBe(0);
  });
});
