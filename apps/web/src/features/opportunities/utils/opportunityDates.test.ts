import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import {
  compareOpportunityDeadlineAsc,
  formatOpportunityDateForApi,
  isOpportunityExpired,
} from "./opportunityDates";

describe("opportunityDates", () => {
  beforeEach(() => {
    vi.useFakeTimers();
    vi.setSystemTime(new Date(2026, 11, 12, 15, 0));
  });

  afterEach(() => {
    vi.useRealTimers();
  });

  it("vaga com prazo passado está encerrada", () => {
    expect(isOpportunityExpired(new Date(2026, 11, 11))).toBe(true);
    expect(isOpportunityExpired(new Date(2026, 11, 13))).toBe(false);
  });

  it("data inválida não conta como encerrada", () => {
    expect(isOpportunityExpired("not-a-date")).toBe(false);
  });

  it("ordena abertas por prazo e encerradas no fim", () => {
    const items = [
      { id: "encerrada", dateEnd: new Date(2026, 10, 1) },
      { id: "depois", dateEnd: new Date(2027, 0, 20) },
      { id: "antes", dateEnd: new Date(2026, 11, 20) },
    ];

    expect(
      [...items].sort(compareOpportunityDeadlineAsc).map((item) => item.id),
    ).toEqual(["antes", "depois", "encerrada"]);
  });

  it("envia a data local como YYYY-MM-DD", () => {
    expect(formatOpportunityDateForApi(new Date(2026, 0, 5, 23, 30))).toBe(
      "2026-01-05",
    );
    expect(formatOpportunityDateForApi("2026-01-05T10:00:00.000Z")).toBe(
      "2026-01-05",
    );
    expect(formatOpportunityDateForApi("2026-01-05")).toBe("2026-01-05");
  });
});
