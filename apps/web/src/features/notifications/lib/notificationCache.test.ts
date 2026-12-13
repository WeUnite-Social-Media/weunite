import { describe, expect, it } from "vitest";
import {
  flattenNotificationPages,
  mapNotificationPages,
  prependNotificationToPages,
  removeNotificationFromPages,
  type NotificationPagesData,
} from "@/features/notifications/lib/notificationCache";
import type {
  Notification,
  NotificationPage,
  NotificationResponse,
} from "@/features/notifications/types/notification.types";

const buildNotification = (
  id: number,
  overrides: Partial<Notification> = {},
): Notification => ({
  id,
  userId: 7,
  type: "POST_LIKE",
  actorId: 9,
  actorName: "Bob",
  actorUsername: "bob",
  message: `notificacao ${id}`,
  relatedEntityId: 55,
  isRead: false,
  createdAt: "2026-12-12T12:00:00Z",
  ...overrides,
});

const buildPage = (
  page: number,
  ids: number[],
  hasNext: boolean,
): NotificationResponse<NotificationPage> => ({
  success: true,
  data: {
    content: ids.map((id) => buildNotification(id)),
    page,
    size: 3,
    totalElements: 6,
    totalPages: 2,
    hasNext,
  },
  message: null,
  error: null,
});

const buildData = (...pages: NotificationResponse<NotificationPage>[]) =>
  ({
    pages,
    pageParams: pages.map((_, index) => index),
  }) as NotificationPagesData;

const idsOf = (data: NotificationPagesData | undefined) =>
  flattenNotificationPages(data).map((notification) => notification.id);

describe("flattenNotificationPages", () => {
  it("junta as paginas na ordem em que foram carregadas", () => {
    const data = buildData(
      buildPage(0, [6, 5, 4], true),
      buildPage(1, [3, 2, 1], false),
    );

    expect(idsOf(data)).toEqual([6, 5, 4, 3, 2, 1]);
  });

  it("descarta ids repetidos e mantem a primeira ocorrencia", () => {
    // Uma notificacao nova no topo desloca as linhas: o ultimo item da pagina 0
    // reaparece como primeiro da pagina 1.
    const data = buildData(
      buildPage(0, [7, 6, 5], true),
      buildPage(1, [5, 4, 3], false),
    );

    expect(idsOf(data)).toEqual([7, 6, 5, 4, 3]);
  });

  it("ignora paginas que falharam e dados ausentes", () => {
    const failed: NotificationResponse<NotificationPage> = {
      success: false,
      data: null,
      message: null,
      error: "Erro",
    };

    expect(idsOf(buildData(buildPage(0, [2, 1], false), failed))).toEqual([
      2, 1,
    ]);
    expect(idsOf(undefined)).toEqual([]);
  });
});

describe("prependNotificationToPages", () => {
  it("insere no topo da primeira pagina e ajusta o total", () => {
    const data = buildData(
      buildPage(0, [6, 5, 4], true),
      buildPage(1, [3, 2, 1], false),
    );

    const result = prependNotificationToPages(data, buildNotification(7));

    expect(idsOf(result)).toEqual([7, 6, 5, 4, 3, 2, 1]);
    expect(result?.pages[0].data?.totalElements).toBe(7);
    expect(result?.pages[1]).toBe(data.pages[1]);
  });

  it("nao insere de novo um id que ja esta em qualquer pagina", () => {
    const data = buildData(
      buildPage(0, [6, 5, 4], true),
      buildPage(1, [3, 2, 1], false),
    );

    expect(prependNotificationToPages(data, buildNotification(2))).toBe(data);
  });

  it("nao cria cache quando a lista ainda nao foi carregada", () => {
    expect(
      prependNotificationToPages(undefined, buildNotification(1)),
    ).toBeUndefined();
    expect(
      prependNotificationToPages(buildData(), buildNotification(1)),
    ).toEqual(buildData());
  });

  it("nao altera o cache original", () => {
    const data = buildData(buildPage(0, [2, 1], false));

    prependNotificationToPages(data, buildNotification(3));

    expect(idsOf(data)).toEqual([2, 1]);
  });
});

describe("mapNotificationPages", () => {
  it("aplica a mudanca em todas as paginas carregadas", () => {
    const data = buildData(
      buildPage(0, [4, 3], true),
      buildPage(1, [2, 1], false),
    );

    const result = mapNotificationPages(data, (notification) => ({
      ...notification,
      isRead: true,
    }));

    expect(flattenNotificationPages(result).every((item) => item.isRead)).toBe(
      true,
    );
    expect(flattenNotificationPages(data).some((item) => item.isRead)).toBe(
      false,
    );
  });

  it("marca so a notificacao pedida", () => {
    const data = buildData(
      buildPage(0, [4, 3], true),
      buildPage(1, [2, 1], false),
    );

    const result = mapNotificationPages(data, (notification) =>
      notification.id === 2 ? { ...notification, isRead: true } : notification,
    );

    expect(
      flattenNotificationPages(result)
        .filter((item) => item.isRead)
        .map((item) => item.id),
    ).toEqual([2]);
  });
});

describe("removeNotificationFromPages", () => {
  it("remove a notificacao e reduz o total", () => {
    const data = buildData(
      buildPage(0, [4, 3], true),
      buildPage(1, [2, 1], false),
    );

    const result = removeNotificationFromPages(data, 3);

    expect(idsOf(result)).toEqual([4, 2, 1]);
    expect(result?.pages[0].data?.totalElements).toBe(5);
  });

  it("devolve o cache vazio sem erro", () => {
    expect(removeNotificationFromPages(undefined, 1)).toBeUndefined();
  });
});
