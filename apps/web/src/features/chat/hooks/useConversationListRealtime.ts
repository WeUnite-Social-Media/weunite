import { useEffect, useMemo } from "react";
import { useQueryClient } from "@tanstack/react-query";
import { useAppWebSocket } from "@/app/providers/useAppWebSocket";
import { chatKeys } from "@/features/chat/state/useChat";

/**
 * Keeps the conversation list (preview, time, unread badge, ordering) fresh by
 * listening to every conversation topic of the user, not only the open one.
 * Without it, a message sent from another client (e.g. the mobile app) in a
 * conversation that is not open here only shows up after a manual refetch.
 */
export const useConversationListRealtime = (
  userId: number,
  conversationIds: number[],
) => {
  const { isConnected, subscribe } = useAppWebSocket();
  const queryClient = useQueryClient();
  const idsKey = useMemo(
    () => [...conversationIds].sort((a, b) => a - b).join(","),
    [conversationIds],
  );

  useEffect(() => {
    if (!isConnected || !userId || !idsKey) {
      return;
    }

    const unsubscribers = idsKey.split(",").map((id) =>
      subscribe(`/topic/conversation/${id}`, () => {
        queryClient.invalidateQueries({
          queryKey: chatKeys.conversationsByUser(userId),
        });
      }),
    );

    return () => {
      unsubscribers.forEach((unsubscribe) => unsubscribe?.());
    };
  }, [isConnected, userId, idsKey, subscribe, queryClient]);
};
