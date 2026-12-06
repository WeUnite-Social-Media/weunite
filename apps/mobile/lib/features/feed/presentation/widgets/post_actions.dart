import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/app_exception.dart';
import '../../domain/entities/post.dart';
import '../../domain/post_events.dart';
import '../../domain/repositories/feed_repository.dart';
import 'create_post_sheet.dart';

/// Owner action: opens the create-post sheet filled with [post]. Lists pick
/// the saved post up through [PostEvents].
Future<void> editPost(BuildContext context, Post post) {
  return showCreatePostSheet(context, editing: post);
}

/// Owner action: asks for confirmation, then deletes [post]. Lists drop it
/// through [PostEvents] (an open detail screen closes itself). Returns
/// whether the post was deleted.
Future<bool> confirmDeletePost(BuildContext context, Post post) async {
  final repository = context.read<FeedRepository>();
  final events = context.read<PostEvents>();
  final messenger = ScaffoldMessenger.of(context);

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Excluir publicacao?'),
      content: const Text(
        'Essa acao nao pode ser desfeita. A publicacao sera removida do seu '
        'perfil e do feed.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Cancelar'),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          style: TextButton.styleFrom(
            foregroundColor: Theme.of(dialogContext).colorScheme.error,
          ),
          child: const Text('Excluir'),
        ),
      ],
    ),
  );
  if (confirmed != true) {
    return false;
  }

  try {
    await repository.deletePost(postId: post.id);
  } on AppException catch (error) {
    messenger.showSnackBar(SnackBar(content: Text(error.message)));
    return false;
  }
  events.postDeleted(post.id);
  messenger.showSnackBar(
    const SnackBar(content: Text('Publicacao excluida.')),
  );
  return true;
}
