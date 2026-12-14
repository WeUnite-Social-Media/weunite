import { describe, expect, it } from "vitest";
import type { Opportunity } from "@/shared/types/opportunity.types";
import { filterOpportunities } from "./opportunityFilter";

const opportunity = (overrides: Partial<Opportunity>): Opportunity =>
  ({
    id: 1,
    title: "Peneira Sub-20",
    description: "Avaliação técnica",
    location: "Santos, SP",
    dateEnd: "2027-01-20",
    skills: [],
    company: { name: "Santos FC", username: "SantosFC" },
    ...overrides,
  }) as Opportunity;

describe("filterOpportunities", () => {
  const list = [
    opportunity({ id: 1 }),
    opportunity({
      id: 2,
      title: "Seletiva Feminina",
      location: "São Paulo, SP",
      company: { name: "Corinthians", username: "corinthians" },
      skills: [{ id: 1, name: "Finalização" }],
    } as Partial<Opportunity>),
  ];

  it("devolve tudo com busca vazia", () => {
    expect(filterOpportunities(list, "   ")).toHaveLength(2);
  });

  it("busca por título, clube, local e habilidade sem diferenciar caixa", () => {
    expect(filterOpportunities(list, "PENEIRA").map((o) => o.id)).toEqual([1]);
    expect(filterOpportunities(list, "corinthians").map((o) => o.id)).toEqual([
      2,
    ]);
    expect(filterOpportunities(list, "santos").map((o) => o.id)).toEqual([1]);
    expect(filterOpportunities(list, "finaliza").map((o) => o.id)).toEqual([2]);
  });
});
