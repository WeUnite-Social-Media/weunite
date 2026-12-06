import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../core/images/optimized_image.dart';
import '../../../profile/presentation/navigation/open_user_profile.dart';
import '../../domain/entities/comment_liker.dart';
import '../../domain/repositories/feed_repository.dart';

const _kLikerAvatarRadius = 20.0;

/// Lists who liked [commentId]; tapping a row opens that user's profile.
Future<void> showCommentLikesSheet(
  BuildContext context, {
  required int commentId,
}) {
  final repository = context.read<FeedRepository>();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => CommentLikesSheet(
      commentId: commentId,
      repository: repository,
    ),
  );
}

class CommentLikesSheet extends StatefulWidget {
  const CommentLikesSheet({
    required this.commentId,
    required this.repository,
    super.key,
  });

  final int commentId;
  final FeedRepository repository;

  @override
  State<CommentLikesSheet> createState() => _CommentLikesSheetState();
}

class _CommentLikesSheetState extends State<CommentLikesSheet> {
  late Future<List<CommentLiker>> _likes;

  @override
  void initState() {
    super.initState();
    _likes = _load();
  }

  Future<List<CommentLiker>> _load() async {
    try {
      return await widget.repository.getCommentLikes(
        commentId: widget.commentId,
      );
    } on AppException catch (error) {
      throw error.message;
    }
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.55,
      minChildSize: 0.35,
      maxChildSize: 0.9,
      builder: (context, scrollController) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 12),
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: Theme.of(context).dividerColor,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'Curtidas',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: FutureBuilder<List<CommentLiker>>(
                future: _likes,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('${snapshot.error}'),
                          const SizedBox(height: 12),
                          OutlinedButton(
                            onPressed: () => setState(() => _likes = _load()),
                            child: const Text('Tentar novamente'),
                          ),
                        ],
                      ),
                    );
                  }
                  final likers = snapshot.data!;
                  if (likers.isEmpty) {
                    return const Center(child: Text('Ainda sem curtidas.'));
                  }
                  return ListView.builder(
                    controller: scrollController,
                    itemCount: likers.length,
                    itemBuilder: (context, index) =>
                        _LikerTile(liker: likers[index]),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _LikerTile extends StatelessWidget {
  const _LikerTile({required this.liker});

  final CommentLiker liker;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: () => openUserProfile(context, liker.id, closeCurrentRoute: true),
      leading: CircleAvatar(
        radius: _kLikerAvatarRadius,
        backgroundImage: liker.avatar == null
            ? null
            : resizedNetworkImage(
                context,
                liker.avatar!,
                logicalWidth: _kLikerAvatarRadius * 2,
              ),
        child: liker.avatar == null
            ? Text(liker.name.isEmpty ? '?' : liker.name[0].toUpperCase())
            : null,
      ),
      title: Text(liker.name),
      subtitle: Text('@${liker.username}'),
    );
  }
}
