part of 'profile_comments_cubit.dart';

class ProfileCommentsState extends Equatable {
  const ProfileCommentsState({
    this.comments = const [],
    this.isLoading = false,
    this.isLoadingMore = false,
    this.hasLoaded = false,
    this.page = 0,
    this.hasMore = true,
    this.loadErrorMessage,
    this.actionErrorMessage,
  });

  final List<Comment> comments;
  final bool isLoading;
  final bool isLoadingMore;
  final bool hasLoaded;
  final int page;
  final bool hasMore;
  final String? loadErrorMessage;
  final String? actionErrorMessage;

  ProfileCommentsState copyWith({
    List<Comment>? comments,
    bool? isLoading,
    bool? isLoadingMore,
    bool? hasLoaded,
    int? page,
    bool? hasMore,
    ValueGetter<String?>? loadErrorMessage,
    ValueGetter<String?>? actionErrorMessage,
  }) {
    return ProfileCommentsState(
      comments: comments ?? this.comments,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasLoaded: hasLoaded ?? this.hasLoaded,
      page: page ?? this.page,
      hasMore: hasMore ?? this.hasMore,
      loadErrorMessage:
          loadErrorMessage != null ? loadErrorMessage() : this.loadErrorMessage,
      actionErrorMessage: actionErrorMessage != null
          ? actionErrorMessage()
          : this.actionErrorMessage,
    );
  }

  @override
  List<Object?> get props => [
        comments,
        isLoading,
        isLoadingMore,
        hasLoaded,
        page,
        hasMore,
        loadErrorMessage,
        actionErrorMessage,
      ];
}
