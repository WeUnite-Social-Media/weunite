import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/app_exception.dart';
import '../../domain/entities/post.dart';
import '../../domain/post_media.dart';
import '../../domain/repositories/feed_repository.dart';

part 'create_post_state.dart';

/// Longest post text the API and apps/web accept (`createPost.schema.ts`).
const kMaxPostTextLength = 500;

/// Text rule for a new post, checked before uploading anything. The API's
/// `@ValidPost` requires text even when an image or video is attached (and
/// answers a text-less post with a generic server error), and apps/web's
/// `createPostSchema` requires 1-500 characters, so the mobile asks for a
/// caption up front instead of letting the upload fail.
String? validatePostText(String content) {
  final text = content.trim();
  if (text.isEmpty) {
    return 'Escreva uma legenda para publicar.';
  }
  if (text.length > kMaxPostTextLength) {
    return 'A legenda deve ter no maximo $kMaxPostTextLength caracteres.';
  }
  return null;
}

/// Creates a post or, given [editing], edits that post of the signed-in
/// user. Editing keeps the current image or video unless a new file is
/// picked: the API can replace media on update but not remove it.
class CreatePostCubit extends Cubit<CreatePostState> {
  CreatePostCubit(this._repository, {Post? editing})
      : super(CreatePostState(editing: editing));

  final FeedRepository _repository;

  void selectMedia(String path) {
    emit(state.copyWith(mediaPath: () => path, errorMessage: () => null));
  }

  void removeMedia() {
    emit(state.copyWith(mediaPath: () => null));
  }

  /// Shows a validation message that did not come from the API (e.g. the
  /// picked file is too large).
  void reportError(String message) {
    emit(state.copyWith(errorMessage: () => message));
  }

  Future<void> submit({required String content}) async {
    if (state.isSubmitting) {
      return;
    }
    final validationError = validatePostText(content);
    if (validationError != null) {
      reportError(validationError);
      return;
    }
    emit(state.copyWith(isSubmitting: true, errorMessage: () => null));
    try {
      final editing = state.editing;
      if (editing == null) {
        await _repository.createPost(
          content: content,
          mediaPath: state.mediaPath,
        );
        emit(state.copyWith(isSubmitting: false, isSuccess: true));
        return;
      }
      final saved = await _repository.updatePost(
        postId: editing.id,
        content: content,
        mediaPath: state.mediaPath,
      );
      emit(
        state.copyWith(
          isSubmitting: false,
          isSuccess: true,
          savedPost: () => _keepViewerState(editing, saved),
        ),
      );
    } on AppException catch (error) {
      emit(
        state.copyWith(
          isSubmitting: false,
          errorMessage: () => error.message,
        ),
      );
    }
  }

  /// The update answer derives counters and the like flag from lists the
  /// API returns; the post on screen already has them right, so only text
  /// and media are taken from the answer.
  Post _keepViewerState(Post before, Post saved) {
    return before.copyWith(
      content: saved.content,
      mediaUrl: saved.mediaUrl,
      mediaType: saved.mediaType,
    );
  }
}
