import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/async_state_view.dart';
import '../../../feed/domain/repositories/feed_repository.dart';
import '../../../feed/presentation/navigation/open_post_detail.dart';
import '../../../profile/presentation/navigation/open_user_profile.dart';
import '../../domain/entities/app_notification.dart';
import '../../domain/entities/notification_filter.dart';
import '../../domain/entities/notification_type.dart';
import '../../domain/notification_grouping.dart';
import '../cubit/notifications_cubit.dart';
import '../widgets/notification_tile.dart';

/// `/notifications`, pushed outside the bottom-nav shell. Its cubit is the
/// same session-scoped `NotificationsCubit` the bell in `AppShell` reads, so
/// the unread badge and the list always agree (see `lib/app/router.dart`).
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _searchController = TextEditingController();
  int? _resolvingNotificationId;

  @override
  void initState() {
    super.initState();
    final cubit = context.read<NotificationsCubit>();
    if (!cubit.state.hasLoaded) {
      cubit.load();
    }
    _searchController.text = cubit.state.query;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Notificacoes')),
      body: BlocConsumer<NotificationsCubit, NotificationsState>(
        listenWhen: (previous, current) =>
            previous.actionErrorMessage != current.actionErrorMessage &&
            current.actionErrorMessage != null,
        listener: (context, state) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(state.actionErrorMessage!)),
          );
          context.read<NotificationsCubit>().dismissActionError();
        },
        builder: (context, state) {
          return AsyncStateView(
            isLoading: state.isLoading,
            errorMessage: state.loadErrorMessage,
            onRetry: () => context.read<NotificationsCubit>().load(),
            child: RefreshIndicator(
              onRefresh: () => context.read<NotificationsCubit>().load(),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: TextField(
                      controller: _searchController,
                      onChanged: (value) => context
                          .read<NotificationsCubit>()
                          .queryChanged(value),
                      decoration: const InputDecoration(
                        hintText: 'Buscar notificacoes...',
                        prefixIcon: Icon(Icons.search),
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  SizedBox(
                    height: 40,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      scrollDirection: Axis.horizontal,
                      itemCount: NotificationFilter.values.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final filter = NotificationFilter.values[index];
                        return ChoiceChip(
                          label: Text(filter.label),
                          selected: state.filter == filter,
                          onSelected: (_) => context
                              .read<NotificationsCubit>()
                              .filterChanged(filter),
                        );
                      },
                    ),
                  ),
                  if (state.hasUnread)
                    Align(
                      alignment: Alignment.centerRight,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                        child: TextButton.icon(
                          onPressed: () => context
                              .read<NotificationsCubit>()
                              .markAllAsRead(),
                          icon: const Icon(Icons.done_all, size: 18),
                          label: const Text('Marcar todas como lidas'),
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Expanded(child: _buildList(context, state)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildList(BuildContext context, NotificationsState state) {
    final visible = state.visibleNotifications;
    final footer = state.hasMore
        ? _LoadMoreFooter(
            // A new key per page: once a page lands, the next footer that
            // comes into view asks for the following one.
            key: ValueKey('load-more-${state.nextPage}'),
            isLoading: state.isLoadingMore,
            onLoadMore: () => context.read<NotificationsCubit>().loadMore(),
          )
        : null;
    if (visible.isEmpty && footer != null) {
      // Older pages may still hold matches for the filter/search.
      return ListView(children: [footer]);
    }
    if (visible.isEmpty) {
      return _EmptyView(
        message: state.notifications.isEmpty
            ? 'Nenhuma notificacao ainda'
            : 'Nenhuma notificacao encontrada',
        showClearFilters: state.hasActiveFilterOrQuery,
        onClearFilters: () {
          _searchController.clear();
          context.read<NotificationsCubit>().clearFilters();
        },
      );
    }

    final grouped = groupNotificationsByPeriod(visible);
    return ListView(
      children: [
        for (final period in NotificationPeriod.values)
          if (grouped[period]!.isNotEmpty)
            _PeriodSection(
              period: period,
              notifications: grouped[period]!,
              resolvingNotificationId: _resolvingNotificationId,
              onTap: (notification) => _onTap(context, notification),
              onDelete: (notification) =>
                  context.read<NotificationsCubit>().delete(notification.id),
            ),
        if (footer != null) footer,
      ],
    );
  }

  void _onTap(BuildContext context, AppNotification notification) {
    if (_resolvingNotificationId != null) {
      return;
    }

    final cubit = context.read<NotificationsCubit>();
    if (!notification.isRead) {
      cubit.markAsRead(notification.id);
    }

    switch (notification.type) {
      case NotificationType.newFollower:
        openUserProfile(context, notification.actorId);
      case NotificationType.newMessage:
        context.push('/chat/${notification.relatedEntityId}');
      case NotificationType.opportunitySubscription:
        context.push(
          '/opportunities/${notification.relatedEntityId}/candidates',
        );
      case NotificationType.postLike:
      case NotificationType.postRepost:
        openPostDetail(context, notification.relatedEntityId);
      case NotificationType.postComment:
      case NotificationType.commentLike:
      case NotificationType.commentReply:
        _openCommentNotification(context, notification);
      case NotificationType.unknown:
        context.go('/feed');
    }
  }

  /// Comment notifications carry the comment id in `relatedEntityId`, not the
  /// post id. Resolve the parent post via `GET /comment/get/detail/{commentId}`
  /// before pushing `/posts/:postId?commentId=:commentId`.
  Future<void> _openCommentNotification(
    BuildContext context,
    AppNotification notification,
  ) async {
    final commentId = notification.relatedEntityId;
    setState(() => _resolvingNotificationId = notification.id);
    try {
      final postId = await context.read<FeedRepository>().getCommentPostId(
            commentId: commentId,
          );
      if (!mounted) {
        return;
      }
      openPostDetail(this.context, postId, commentId: commentId);
    } on AppException catch (error) {
      if (!mounted) {
        return;
      }
      final message = error.statusCode == 404
          ? 'Esta publicacao nao esta mais disponivel.'
          : error.message;
      ScaffoldMessenger.of(this.context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    } finally {
      if (mounted) {
        setState(() => _resolvingNotificationId = null);
      }
    }
  }
}

class _PeriodSection extends StatelessWidget {
  const _PeriodSection({
    required this.period,
    required this.notifications,
    required this.resolvingNotificationId,
    required this.onTap,
    required this.onDelete,
  });

  final NotificationPeriod period;
  final List<AppNotification> notifications;
  final int? resolvingNotificationId;
  final ValueChanged<AppNotification> onTap;
  final ValueChanged<AppNotification> onDelete;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Text(
            period.label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: AppColors.mutedForeground,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.4,
                ),
          ),
        ),
        for (final notification in notifications)
          NotificationTile(
            notification: notification,
            isResolving: resolvingNotificationId == notification.id,
            onTap: () => onTap(notification),
            onDelete: () => onDelete(notification),
          ),
      ],
    );
  }
}

class _EmptyView extends StatelessWidget {
  const _EmptyView({
    required this.message,
    required this.showClearFilters,
    required this.onClearFilters,
  });

  final String message;
  final bool showClearFilters;
  final VoidCallback onClearFilters;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.notifications_none,
              size: 48,
              color: AppColors.mutedForeground,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: AppColors.mutedForeground),
            ),
            if (showClearFilters) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: onClearFilters,
                child: const Text('Limpar filtros'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Last item of the list while the API has older pages. The list builds it
/// lazily, only when it is about to scroll into view, so building it is the
/// "reached the end" signal: it asks for the next page right away (this also
/// covers a first page too short to scroll). If that fails (snackbar), the
/// button retries.
class _LoadMoreFooter extends StatefulWidget {
  const _LoadMoreFooter({
    required this.isLoading,
    required this.onLoadMore,
    super.key,
  });

  final bool isLoading;
  final VoidCallback onLoadMore;

  @override
  State<_LoadMoreFooter> createState() => _LoadMoreFooterState();
}

class _LoadMoreFooterState extends State<_LoadMoreFooter> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !widget.isLoading) {
        widget.onLoadMore();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: widget.isLoading
            ? const CircularProgressIndicator()
            : TextButton(
                onPressed: widget.onLoadMore,
                child: const Text('Carregar mais'),
              ),
      ),
    );
  }
}
