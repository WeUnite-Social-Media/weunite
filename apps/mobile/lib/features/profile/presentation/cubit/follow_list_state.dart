part of 'follow_list_cubit.dart';

class FollowListState extends Equatable {
  const FollowListState({
    this.isLoading = true,
    this.isLoadingMore = false,
    this.hasLoaded = false,
    this.users = const [],
    this.nextPage = 0,
    this.hasMore = false,
    this.loadErrorMessage,
    this.isPrivate = false,
    this.actionErrorMessage,
  });

  final bool isLoading;
  final bool isLoadingMore;
  final bool hasLoaded;
  final List<Profile> users;
  final int nextPage;
  final bool hasMore;

  /// Only set when there is nothing to show (replaces the list).
  final String? loadErrorMessage;

  /// The API refused the list with 403: the account is private and the
  /// viewer isn't an accepted follower. Shown as a locked state with
  /// [loadErrorMessage], without retry: asking again won't change it.
  final bool isPrivate;

  /// Failure while data is already on screen (shown as a SnackBar).
  final String? actionErrorMessage;

  FollowListState copyWith({
    bool? isLoading,
    bool? isLoadingMore,
    bool? hasLoaded,
    List<Profile>? users,
    int? nextPage,
    bool? hasMore,
    ValueGetter<String?>? loadErrorMessage,
    bool? isPrivate,
    ValueGetter<String?>? actionErrorMessage,
  }) {
    return FollowListState(
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasLoaded: hasLoaded ?? this.hasLoaded,
      users: users ?? this.users,
      nextPage: nextPage ?? this.nextPage,
      hasMore: hasMore ?? this.hasMore,
      loadErrorMessage:
          loadErrorMessage != null ? loadErrorMessage() : this.loadErrorMessage,
      isPrivate: isPrivate ?? this.isPrivate,
      actionErrorMessage: actionErrorMessage != null
          ? actionErrorMessage()
          : this.actionErrorMessage,
    );
  }

  @override
  List<Object?> get props => [
        isLoading,
        isLoadingMore,
        hasLoaded,
        users,
        nextPage,
        hasMore,
        loadErrorMessage,
        isPrivate,
        actionErrorMessage,
      ];
}
