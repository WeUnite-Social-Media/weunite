part of 'create_post_cubit.dart';

class CreatePostState extends Equatable {
  const CreatePostState({
    this.isSubmitting = false,
    this.errorMessage,
    this.isSuccess = false,
    this.mediaPath,
    this.editing,
    this.savedPost,
  });

  final bool isSubmitting;
  final String? errorMessage;
  final bool isSuccess;

  /// Local path of the image or video picked to go with the post, if any.
  final String? mediaPath;

  /// The post being edited; null when creating a new one.
  final Post? editing;

  /// After a successful edit, the post as it should now show in lists.
  final Post? savedPost;

  bool get isEditing => editing != null;

  /// Whether [mediaPath] is a video (by extension, see [isVideoFile]).
  bool get hasVideo => mediaPath != null && isVideoFile(mediaPath!);

  CreatePostState copyWith({
    bool? isSubmitting,
    ValueGetter<String?>? errorMessage,
    bool? isSuccess,
    ValueGetter<String?>? mediaPath,
    ValueGetter<Post?>? savedPost,
  }) {
    return CreatePostState(
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: errorMessage != null ? errorMessage() : this.errorMessage,
      isSuccess: isSuccess ?? this.isSuccess,
      mediaPath: mediaPath != null ? mediaPath() : this.mediaPath,
      editing: editing,
      savedPost: savedPost != null ? savedPost() : this.savedPost,
    );
  }

  @override
  List<Object?> get props => [
        isSubmitting,
        errorMessage,
        isSuccess,
        mediaPath,
        editing,
        savedPost,
      ];
}
