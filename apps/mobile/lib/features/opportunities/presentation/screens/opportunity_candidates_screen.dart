import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/images/optimized_image.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../profile/presentation/navigation/open_user_profile.dart';
import '../../domain/entities/opportunity_candidate.dart';
import '../../domain/repositories/opportunity_repository.dart';
import '../cubit/opportunity_candidates_cubit.dart';

/// Athletes subscribed to one opportunity
/// (`GET /subscriber/subscribers/{opportunityId}`), reached from
/// `/opportunities/:opportunityId/candidates`. Tapping an athlete opens their
/// profile.
class OpportunityCandidatesScreen extends StatelessWidget {
  const OpportunityCandidatesScreen({
    required this.opportunityId,
    super.key,
  });

  final int opportunityId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => OpportunityCandidatesCubit(
        repository: context.read<OpportunityRepository>(),
        opportunityId: opportunityId,
      )..load(),
      child: const _OpportunityCandidatesView(),
    );
  }
}

class _OpportunityCandidatesView extends StatelessWidget {
  const _OpportunityCandidatesView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Candidatos')),
      body:
          BlocConsumer<OpportunityCandidatesCubit, OpportunityCandidatesState>(
        listenWhen: (previous, current) =>
            current.actionErrorMessage != null &&
            previous.actionErrorMessage != current.actionErrorMessage,
        listener: (context, state) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(state.actionErrorMessage!)),
          );
          context.read<OpportunityCandidatesCubit>().dismissActionError();
        },
        builder: (context, state) {
          if (state.isLoading && state.candidates.isEmpty) {
            return const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 12),
                  Text('Carregando candidatos...'),
                ],
              ),
            );
          }

          if (state.loadErrorMessage != null) {
            return _CandidatesMessage(
              text: state.loadErrorMessage!,
              onRetry: () => context.read<OpportunityCandidatesCubit>().load(),
            );
          }

          if (state.candidates.isEmpty) {
            return const _CandidatesMessage(
              icon: Icons.groups_outlined,
              title: 'Nenhum atleta inscrito ainda',
              text: 'As candidaturas aparecerao aqui assim que os atletas se '
                  'inscreverem.',
            );
          }

          return RefreshIndicator(
            onRefresh: () => context.read<OpportunityCandidatesCubit>().load(),
            child: NotificationListener<ScrollNotification>(
              onNotification: (notification) {
                if (notification.metrics.extentAfter < 300) {
                  context.read<OpportunityCandidatesCubit>().loadMore();
                }
                return false;
              },
              child: ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(vertical: 8),
                itemCount:
                    state.candidates.length + (state.isLoadingMore ? 1 : 0),
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  if (index >= state.candidates.length) {
                    return const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  return _CandidateTile(candidate: state.candidates[index]);
                },
              ),
            ),
          );
        },
      ),
    );
  }
}

class _CandidateTile extends StatelessWidget {
  const _CandidateTile({required this.candidate});

  final OpportunityCandidate candidate;

  @override
  Widget build(BuildContext context) {
    final avatarUrl = candidate.avatarUrl;
    return ListTile(
      leading: CircleAvatar(
        backgroundImage: avatarUrl == null
            ? null
            : resizedNetworkImage(context, avatarUrl, logicalWidth: 40),
        child: avatarUrl == null ? Text(_initial(candidate.name)) : null,
      ),
      title: Text(candidate.name),
      subtitle: Text('@${candidate.username}'),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => openUserProfile(context, candidate.athleteId),
    );
  }

  static String _initial(String name) {
    final trimmed = name.trim();
    return trimmed.isEmpty ? '?' : trimmed.characters.first.toUpperCase();
  }
}

class _CandidatesMessage extends StatelessWidget {
  const _CandidatesMessage({
    required this.text,
    this.icon,
    this.title,
    this.onRetry,
  });

  final IconData? icon;
  final String? title;
  final String text;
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
              Icon(icon, size: 48, color: AppColors.mutedForeground),
              const SizedBox(height: 12),
            ],
            if (title != null) ...[
              Text(
                title!,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
            ],
            Text(
              text,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.mutedForeground,
                  ),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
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
