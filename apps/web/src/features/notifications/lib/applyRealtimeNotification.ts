import type { QueryClient } from "@tanstack/react-query";
import { notificationKeys } from "@/features/notifications/state/useNotifications";
import type {
  Notification,
  NotificationCount,
  NotificationResponse,
} from "@/features/notifications/types/notification.types";

export const applyRealtimeNotification = (
  queryClient: QueryClient,
  userId: number,
  notification: Notification,
): boolean => {
  let isDuplicate = false;

  queryClient.setQueryData<NotificationResponse<Notification[]>>(
    notificationKeys.list(userId),
    (currentData) => {
      const currentNotifications =
        currentData?.success && currentData.data ? currentData.data : [];

      if (
        currentNotifications.some(
          (currentNotification) => currentNotification.id === notification.id,
        )
      ) {
        isDuplicate = true;
        return currentData;
      }

      return {
        success: true,
        data: [notification, ...currentNotifications],
        message: currentData?.message ?? null,
        error: null,
      };
    },
  );

  if (isDuplicate) {
    return false;
  }

  queryClient.setQueryData<NotificationResponse<NotificationCount>>(
    notificationKeys.unreadCount(userId),
    (currentData) => {
      const currentUnreadCount =
        currentData?.success && currentData.data
          ? currentData.data.unreadCount
          : 0;

      return {
        success: true,
        data: {
          unreadCount: notification.isRead
            ? currentUnreadCount
            : currentUnreadCount + 1,
        },
        message: currentData?.message ?? null,
        error: null,
      };
    },
  );

  return true;
};
