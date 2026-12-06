part of 'post_detail_cubit.dart';

class PostDetailState extends Equatable {
  const PostDetailState({
    this.post,
    this.isLoading = true,
    this.notFound = false,
    this.isLikePending = false,
    this.loadErrorMessage,
    this.actionErrorMessage,
  });

  final Post? post;
  final bool isLoading;

  /// The API answered 404: the post doesn't exist or was removed.
  final bool notFound;
  final bool isLikePending;
  final String? loadErrorMessage;
  final String? actionErrorMessage;

  PostDetailState copyWith({
    Post? post,
    bool? isLoading,
    bool? notFound,
    bool? isLikePending,
    ValueGetter<String?>? loadErrorMessage,
    ValueGetter<String?>? actionErrorMessage,
  }) {
    return PostDetailState(
      post: post ?? this.post,
      isLoading: isLoading ?? this.isLoading,
      notFound: notFound ?? this.notFound,
      isLikePending: isLikePending ?? this.isLikePending,
      loadErrorMessage:
          loadErrorMessage != null ? loadErrorMessage() : this.loadErrorMessage,
      actionErrorMessage: actionErrorMessage != null
          ? actionErrorMessage()
          : this.actionErrorMessage,
    );
  }

  @override
  List<Object?> get props => [
        post,
        isLoading,
        notFound,
        isLikePending,
        loadErrorMessage,
        actionErrorMessage,
      ];
}
