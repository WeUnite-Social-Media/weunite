import { useEffect } from "react";
import { useQueryClient } from "@tanstack/react-query";
import { useAppWebSocket } from "@/app/providers/useAppWebSocket";
import { notificationKeys } from "@/features/notifications/state/useNotifications";
import {
  prependNotificationToPages,
  type NotificationPagesData,
} from "@/features/notifications/lib/notificationCache";
import type {
  Notification,
  NotificationCount,
  NotificationResponse,
} from "@/features/notifications/types/notification.types";

export const useNotificationRealtime = (userId?: number) => {
  const queryClient = useQueryClient();
  const { isConnected, subscribe } = useAppWebSocket();

  useEffect(() => {
    if (!userId || !isConnected) {
      return;
    }

    return subscribe(`/topic/user/${userId}/notifications`, (messageBody) => {
      try {
        const notification = JSON.parse(messageBody) as Notification;

        // New notifications go on top of the first loaded page; the other pages are not
        // refetched (the list is paginated, so a refetch would reload every page).
        queryClient.setQueryData<NotificationPagesData>(
          notificationKeys.list(userId),
          (currentData) =>
            prependNotificationToPages(currentData, notification),
        );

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

        queryClient.invalidateQueries({
          queryKey: notificationKeys.unreadCount(userId),
          refetchType: "active",
        });
      } catch (error) {
        console.error("Erro ao processar notificacao em tempo real:", error);
      }
    });
  }, [isConnected, queryClient, subscribe, userId]);
};
