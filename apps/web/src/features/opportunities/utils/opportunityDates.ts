const DATE_ONLY = /^(\d{4})-(\d{2})-(\d{2})$/;

/**
 * The API sends `dateEnd` as a LocalDate ("2026-12-24"). `new Date()` reads
 * that as midnight UTC, which in Brazil is still the day before: the deadline
 * showed one day early, the opportunity closed on its last day, and every save
 * from the edit form moved it back one more day. Date-only strings are read
 * as the local calendar day instead.
 */
export const parseOpportunityDate = (value: Date | string): Date => {
  if (value instanceof Date) {
    return new Date(value);
  }

  const match = DATE_ONLY.exec(value);

  if (match) {
    return new Date(Number(match[1]), Number(match[2]) - 1, Number(match[3]));
  }

  return new Date(value);
};

export const formatOpportunityDeadline = (value: Date | string) => {
  const date = parseOpportunityDate(value);

  if (Number.isNaN(date.getTime())) {
    return "";
  }

  return date.toLocaleDateString("pt-BR", {
    day: "2-digit",
    month: "2-digit",
    year: "numeric",
  });
};

export const isDateOnOrAfterToday = (value: Date) => {
  const date = new Date(value);
  const today = new Date();

  date.setHours(0, 0, 0, 0);
  today.setHours(0, 0, 0, 0);

  return date >= today;
};

export const isOpportunityExpired = (value: Date | string) => {
  const date = parseOpportunityDate(value);

  if (Number.isNaN(date.getTime())) {
    return false;
  }

  return !isDateOnOrAfterToday(date);
};

export const compareOpportunityDeadlineAsc = <
  T extends { dateEnd: Date | string },
>(
  first: T,
  second: T,
) => {
  const firstExpired = isOpportunityExpired(first.dateEnd);
  const secondExpired = isOpportunityExpired(second.dateEnd);

  if (firstExpired !== secondExpired) {
    return firstExpired ? 1 : -1;
  }

  return (
    parseOpportunityDate(first.dateEnd).getTime() -
    parseOpportunityDate(second.dateEnd).getTime()
  );
};

export const formatOpportunityDateForApi = (value: Date | string) => {
  if (typeof value === "string") {
    return value.includes("T") ? value.slice(0, 10) : value;
  }

  const year = value.getFullYear();
  const month = String(value.getMonth() + 1).padStart(2, "0");
  const day = String(value.getDate()).padStart(2, "0");

  return `${year}-${month}-${day}`;
};
