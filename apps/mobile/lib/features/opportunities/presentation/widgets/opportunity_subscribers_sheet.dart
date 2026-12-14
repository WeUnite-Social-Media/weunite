import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/network/media_url.dart';
import '../../../profile/presentation/navigation/open_user_profile.dart';
import '../../domain/entities/opportunity.dart';
import '../../domain/entities/opportunity_subscriber.dart';
import '../../domain/repositories/opportunity_repository.dart';
import '../cubit/opportunity_subscribers_cubit.dart';

/// Opens the list of athletes who applied to [opportunity] (company owner
/// only; the API refuses anyone else and the error is shown in the sheet).
Future<void> showOpportunitySubscribersSheet(
  BuildContext context, {
  required Opportunity opportunity,
}) {
  final repository = context.read<OpportunityRepository>();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => BlocProvider(
      create: (_) => OpportunitySubscribersCubit(
        repository,
        opportunityId: opportunity.id,
      )..load(),
      child: OpportunitySubscribersSheet(title: opportunity.title),
    ),
  );
}

class OpportunitySubscribersSheet extends StatelessWidget {
  const OpportunitySubscribersSheet({required this.title, super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      builder: (context, controller) {
        return BlocConsumer<OpportunitySubscribersCubit,
            OpportunitySubscribersState>(
          listenWhen: (_, current) => current.actionErrorMessage != null,
          listener: (context, state) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(state.actionErrorMessage!)),
            );
            context.read<OpportunitySubscribersCubit>().dismissActionError();
          },
          builder: (context, state) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                  child: Text(
                    'Inscritos',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
                Expanded(child: _body(context, state, controller)),
              ],
            );
          },
        );
      },
    );
  }

  Widget _body(
    BuildContext context,
    OpportunitySubscribersState state,
    ScrollController controller,
  ) {
    final cubit = context.read<OpportunitySubscribersCubit>();
    if (state.isLoading && !state.hasLoaded) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.loadErrorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(state.loadErrorMessage!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: cubit.load,
                child: const Text('Tentar novamente'),
              ),
            ],
          ),
        ),
      );
    }
    if (state.subscribers.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Ninguem se inscreveu ainda.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final showsFooter = state.hasMore || state.isLoadingMore;
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.metrics.axis == Axis.vertical &&
            notification.metrics.extentAfter < 300) {
          cubit.loadMore();
        }
        return false;
      },
      child: ListView.builder(
        controller: controller,
        itemCount: state.subscribers.length + (showsFooter ? 1 : 0),
        itemBuilder: (context, index) {
          if (index >= state.subscribers.length) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: state.isLoadingMore
                    ? const SizedBox.square(
                        dimension: 24,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : TextButton(
                        onPressed: cubit.loadMore,
                        child: const Text('Carregar mais'),
                      ),
              ),
            );
          }
          return _SubscriberTile(subscriber: state.subscribers[index]);
        },
      ),
    );
  }
}

class _SubscriberTile extends StatelessWidget {
  const _SubscriberTile({required this.subscriber});

  final OpportunitySubscriber subscriber;

  @override
  Widget build(BuildContext context) {
    final avatar = subscriber.avatar;
    final position = subscriber.position?.trim();
    return ListTile(
      onTap: () => openUserProfile(
        context,
        subscriber.athleteId,
        closeCurrentRoute: true,
      ),
      leading: CircleAvatar(
        backgroundImage:
            avatar == null ? null : NetworkImage(resolveMediaUrl(avatar)),
        child: avatar == null ? Text(_initial(subscriber.name)) : null,
      ),
      title: Text(subscriber.name),
      subtitle: Text(
        position == null || position.isEmpty
            ? '@${subscriber.username}'
            : '@${subscriber.username} · $position',
      ),
    );
  }

  String _initial(String name) {
    final trimmed = name.trim();
    return trimmed.isEmpty ? '?' : trimmed.substring(0, 1).toUpperCase();
  }
}
