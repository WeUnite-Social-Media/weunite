import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../domain/entities/follow_list_kind.dart';
import '../../domain/repositories/profile_repository.dart';
import '../cubit/follow_list_cubit.dart';

/// Followers or following of a user, reached from `/profile/:userId/followers`
/// and `/profile/:userId/following`. Tapping a person opens their profile.
class FollowListScreen extends StatelessWidget {
  const FollowListScreen({
    required this.userId,
    required this.kind,
    super.key,
  });

  final int userId;
  final FollowListKind kind;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => FollowListCubit(
        repository: context.read<ProfileRepository>(),
        userId: userId,
        kind: kind,
      )..load(),
      child: _FollowListView(kind: kind),
    );
  }
}

class _FollowListView extends StatelessWidget {
  const _FollowListView({required this.kind});

  final FollowListKind kind;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(kind.title)),
      body: BlocConsumer<FollowListCubit, FollowListState>(
        listenWhen: (previous, current) =>
            current.actionErrorMessage != null &&
            previous.actionErrorMessage != current.actionErrorMessage,
        listener: (context, state) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(state.actionErrorMessage!)),
          );
          context.read<FollowListCubit>().dismissActionError();
        },
        builder: (context, state) {
          if (state.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (state.isPrivate) {
            return _Message(
              icon: Icons.lock_outline,
              text: state.loadErrorMessage ?? kPrivateAccountMessage,
            );
          }
          if (state.loadErrorMessage != null) {
            return _Message(
              text: state.loadErrorMessage!,
              onRetry: () => context.read<FollowListCubit>().load(),
            );
          }
          if (state.users.isEmpty) {
            return _Message(text: kind.emptyMessage);
          }
          return RefreshIndicator(
            onRefresh: () => context.read<FollowListCubit>().load(),
            child: NotificationListener<ScrollNotification>(
              onNotification: (notification) {
                if (notification.metrics.extentAfter < 300) {
                  context.read<FollowListCubit>().loadMore();
                }
                return false;
              },
              child: ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: state.users.length + (state.hasMore ? 1 : 0),
                itemBuilder: (context, index) {
                  if (index >= state.users.length) {
                    return const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  final user = state.users[index];
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundImage: user.profileImg == null
                          ? null
                          : NetworkImage(user.profileImg!),
                      child: user.profileImg == null
                          ? Text(_initial(user.name))
                          : null,
                    ),
                    title: Text(user.name),
                    subtitle: Text('@${user.username}'),
                    onTap: () => context.push('/profile/${user.id}'),
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }

  static String _initial(String name) {
    final trimmed = name.trim();
    return trimmed.isEmpty ? '?' : trimmed.characters.first.toUpperCase();
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.text, this.icon, this.onRetry});

  final String text;
  final IconData? icon;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 48,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: 12),
            ],
            Text(text, textAlign: TextAlign.center),
            if (onRetry != null) ...[
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: onRetry,
                child: const Text('Tentar novamente'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
