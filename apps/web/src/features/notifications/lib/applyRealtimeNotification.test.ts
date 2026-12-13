import { QueryClient } from "@tanstack/react-query";
import { describe, expect, it } from "vitest";
import { applyRealtimeNotification } from "@/features/notifications/lib/applyRealtimeNotification";
import { notificationKeys } from "@/features/notifications/state/useNotifications";
import type {
  Notification,
  NotificationCount,
  NotificationResponse,
} from "@/features/notifications/types/notification.types";

const buildNotification = (
  overrides: Partial<Notification> = {},
): Notification => ({
  id: 101,
  userId: 7,
  type: "POST_LIKE",
  actorId: 9,
  actorName: "Bob",
  actorUsername: "bob",
  message: "curtiu seu post",
  relatedEntityId: 55,
  isRead: false,
  createdAt: "2026-12-12T12:00:00Z",
  ...overrides,
});

describe("applyRealtimeNotification", () => {
  it("nao incrementa unreadCount novamente quando a mesma notificacao chega duplicada", () => {
    const queryClient = new QueryClient();
    const notification = buildNotification({ id: 101, isRead: false });

    applyRealtimeNotification(queryClient, 7, notification);
    applyRealtimeNotification(queryClient, 7, notification);

    const list = queryClient.getQueryData<NotificationResponse<Notification[]>>(
      notificationKeys.list(7),
    );
    const count = queryClient.getQueryData<
      NotificationResponse<NotificationCount>
    >(notificationKeys.unreadCount(7));

    expect(list?.data).toHaveLength(1);
    expect(count?.data?.unreadCount).toBe(1);
  });

  it("nao incrementa unreadCount quando a notificacao ja chega como lida", () => {
    const queryClient = new QueryClient();
    const notification = buildNotification({ id: 102, isRead: true });

    applyRealtimeNotification(queryClient, 7, notification);

    const count = queryClient.getQueryData<
      NotificationResponse<NotificationCount>
    >(notificationKeys.unreadCount(7));

    expect(count?.data?.unreadCount).toBe(0);
  });
});
