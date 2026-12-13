import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../core/images/optimized_image.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/weunite_card.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../profile/presentation/navigation/open_user_profile.dart';
import '../../../reporting/domain/entities/report_entity_type.dart';
import '../../../reporting/presentation/widgets/report_sheet.dart';
import '../../domain/entities/post.dart';
import 'post_actions.dart';
import 'post_video.dart';

/// Longest a post's text shows in the report sheet's "Denunciando: ..."
/// preview before it's truncated with "...", matching apps/web's
/// `Post.tsx` (`postText.substring(0, 50) + "..."`).
const _kReportTitleMaxLength = 50;

const _kMediaMaxHeight = 420.0;
const _kAvatarSize = 40.0;

final _dateFormat = DateFormat('dd/MM');

class PostCard extends StatelessWidget {
  const PostCard({
    required this.post,
    this.onLike,
    this.onComments,
    this.onOpen,
    this.enableAuthorNavigation = true,
    this.videoControllerFactory,
    super.key,
  });

  final Post post;
  final VoidCallback? onLike;
  final VoidCallback? onComments;

  /// Tapping the post's text or image opens its detail screen. Null where
  /// the card already is that screen. Videos keep their own tap (controls).
  final VoidCallback? onOpen;

  /// Tapping the author's avatar or name opens their profile. Disable it
  /// where the list already belongs to that author's profile.
  final bool enableAuthorNavigation;

  /// Player factory for video posts; tests inject a fake.
  final VideoControllerFactory? videoControllerFactory;

  @override
  Widget build(BuildContext context) {
    final canOpenAuthor = enableAuthorNavigation && post.authorId != null;
    // Display-only decision (which three-dot menu items show), the same
    // exception `openUserProfile` already makes for navigation: the id is
    // never forwarded to a repository/API call from here. Acting on behalf
    // of the signed-in user still goes through `CurrentUserProvider`
    // (`ReportRepositoryImpl` resolves it for the actual report request).
    final currentUserId = context.select((AuthCubit c) => c.state.user?.id);
    final isOwner = post.authorId != null && post.authorId == currentUserId;
    return WeUniteCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            onTap: canOpenAuthor
                ? () => openUserProfile(context, post.authorId)
                : null,
            leading: CircleAvatar(
              backgroundImage: post.authorAvatar == null
                  ? null
                  : resizedNetworkImage(
                      context,
                      post.authorAvatar!,
                      logicalWidth: _kAvatarSize,
                    ),
              child: post.authorAvatar == null
                  ? Text(_initials(post.authorName))
                  : null,
            ),
            title: Text(post.authorName),
            subtitle: Text('@${post.authorUsername}'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_dateFormat.format(post.createdAt)),
                // Same three-dot menu as apps/web's `Post.tsx`: "Editar" and
                // "Excluir" for the post's owner, "Denunciar" for everyone
                // else. The web's "Compartilhar" is left out (it has no
                // public post route; its share button is a no-op).
                PopupMenuButton<_PostMenuAction>(
                  icon: const Icon(Icons.more_vert),
                  tooltip: 'Mais opcoes',
                  onSelected: (action) => _onMenuAction(context, action),
                  itemBuilder: (context) => isOwner
                      ? const [
                          PopupMenuItem<_PostMenuAction>(
                            value: _PostMenuAction.edit,
                            child: _MenuRow(
                              icon: Icons.edit_outlined,
                              label: 'Editar',
                            ),
                          ),
                          PopupMenuItem<_PostMenuAction>(
                            value: _PostMenuAction.delete,
                            child: _MenuRow(
                              icon: Icons.delete_outline,
                              label: 'Excluir',
                              color: AppColors.destructive,
                            ),
                          ),
                        ]
                      : const [
                          PopupMenuItem<_PostMenuAction>(
                            value: _PostMenuAction.report,
                            child: _MenuRow(
                              icon: Icons.flag_outlined,
                              label: 'Denunciar',
                              color: AppColors.destructive,
                            ),
                          ),
                        ],
                ),
              ],
            ),
          ),
          if (post.content?.isNotEmpty ?? false)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onOpen,
              child: Text(post.content!),
            ),
          if (post.mediaUrl != null) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  // Fixed height (square, capped) so the card never changes
                  // size between placeholder, error and loaded image.
                  final height =
                      width < _kMediaMaxHeight ? width : _kMediaMaxHeight;
                  if (post.hasVideo) {
                    return PostVideo(
                      url: post.mediaUrl!,
                      width: width,
                      height: height,
                      controllerFactory: videoControllerFactory,
                    );
                  }
                  return GestureDetector(
                    onTap: onOpen,
                    child: SizedBox(
                      width: width,
                      height: height,
                      child: Image(
                        image: resizedNetworkImage(
                          context,
                          post.mediaUrl!,
                          logicalWidth: width,
                        ),
                        fit: BoxFit.cover,
                        loadingBuilder: (context, child, progress) {
                          if (progress == null) {
                            return child;
                          }
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        },
                        errorBuilder: (context, error, stackTrace) => Center(
                          child: Icon(
                            Icons.broken_image_outlined,
                            color: Theme.of(context).disabledColor,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              IconButton(
                onPressed: onLike,
                icon: Icon(
                  post.likedByViewer ? Icons.favorite : Icons.favorite_border,
                ),
                color: post.likedByViewer
                    ? Theme.of(context).colorScheme.error
                    : null,
              ),
              // Flexible so big counts with large text shrink instead of
              // pushing the row past a narrow screen.
              Flexible(
                child: Text(
                  '${post.likesCount}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 16),
              IconButton(
                onPressed: onComments,
                icon: const Icon(Icons.mode_comment_outlined),
              ),
              Flexible(
                child: Text(
                  '${post.commentsCount}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _initials(String value) {
    final words = value.trim().split(RegExp(r'\s+'));
    return words.take(2).map((word) => word[0].toUpperCase()).join();
  }

  void _onMenuAction(BuildContext context, _PostMenuAction action) {
    switch (action) {
      case _PostMenuAction.edit:
        editPost(context, post);
      case _PostMenuAction.delete:
        confirmDeletePost(context, post);
      case _PostMenuAction.report:
        showReportSheet(
          context,
          type: ReportEntityType.post,
          entityId: post.id,
          entityTitle: _reportTitle(post.content),
        );
    }
  }

  /// "Denunciando: ..." preview text — `null` when the post has no text
  /// (e.g. image-only), truncated at [_kReportTitleMaxLength] otherwise,
  /// mirroring apps/web's `Post.tsx`.
  String? _reportTitle(String? content) {
    if (content == null || content.isEmpty) {
      return null;
    }
    if (content.length <= _kReportTitleMaxLength) {
      return content;
    }
    return '${content.substring(0, _kReportTitleMaxLength)}...';
  }
}

enum _PostMenuAction { edit, delete, report }

class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.icon, required this.label, this.color});

  final IconData icon;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color),
        const SizedBox(width: 8),
        Text(label, style: TextStyle(color: color)),
      ],
    );
  }
}
