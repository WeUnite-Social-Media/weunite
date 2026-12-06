part of 'chat_cubit.dart';

class ChatState extends Equatable {
  const ChatState({
    this.conversations = const [],
    this.presences = const {},
    this.isLoading = false,
    this.hasLoaded = false,
    this.loadErrorMessage,
    this.actionErrorMessage,
  });

  final List<Conversation> conversations;

  /// Online status of each conversation peer, by user id.
  final Map<int, UserPresence> presences;

  bool isPeerOnline(Conversation conversation) {
    final peerId = conversation.peerUserId;
    return peerId != null && (presences[peerId]?.isOnline ?? false);
  }

  final bool isLoading;
  final bool hasLoaded;
  final String? loadErrorMessage;
  final String? actionErrorMessage;

  /// Unread messages across every conversation — what the bottom-nav badge
  /// shows. Derived from the same list the Chat tab renders, so there is no
  /// second counter to keep in sync.
  int get totalUnreadCount => conversations.fold(
        0,
        (total, conversation) => total + conversation.unreadCount,
      );

  ChatState copyWith({
    List<Conversation>? conversations,
    Map<int, UserPresence>? presences,
    bool? isLoading,
    bool? hasLoaded,
    ValueGetter<String?>? loadErrorMessage,
    ValueGetter<String?>? actionErrorMessage,
  }) {
    return ChatState(
      conversations: conversations ?? this.conversations,
      presences: presences ?? this.presences,
      isLoading: isLoading ?? this.isLoading,
      hasLoaded: hasLoaded ?? this.hasLoaded,
      loadErrorMessage:
          loadErrorMessage != null ? loadErrorMessage() : this.loadErrorMessage,
      actionErrorMessage: actionErrorMessage != null
          ? actionErrorMessage()
          : this.actionErrorMessage,
    );
  }

  @override
  List<Object?> get props => [
        conversations,
        presences,
        isLoading,
        hasLoaded,
        loadErrorMessage,
        actionErrorMessage,
      ];
}
