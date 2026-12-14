import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/widgets/async_state_view.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../domain/entities/opportunity.dart';
import '../../domain/opportunity_filter.dart';
import '../cubit/opportunities_cubit.dart';
import '../widgets/create_opportunity_sheet.dart';
import '../widgets/opportunity_card.dart';
import '../widgets/opportunity_detail_route.dart';
import '../widgets/opportunity_suggestions_carousel.dart';

/// Opportunities tab: "Peneiras" (try-outs, for athletes) and "Vagas" (job
/// openings, for professionals), each a listing with its own cubit, search and
/// scroll position. Both are provided by the router; a tab re-provides its
/// cubit as an [OpportunitiesCubit], so the cards, the detail sheet and the
/// create form below it don't need to know which of the two they belong to.
class OpportunitiesScreen extends StatefulWidget {
  const OpportunitiesScreen({super.key});

  @override
  State<OpportunitiesScreen> createState() => _OpportunitiesScreenState();
}

class _OpportunitiesScreenState extends State<OpportunitiesScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController =
      TabController(length: OpportunityType.values.length, vsync: this);

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tryouts = context.read<OpportunitiesCubit>();
    final jobs = context.read<JobOpportunitiesCubit>();
    // The tabs' ink needs a Material ancestor even where the screen is not
    // under a Scaffold (the shell has one; the transparent one costs nothing).
    return Material(
      type: MaterialType.transparency,
      child: Column(
        children: [
          TabBar(
            controller: _tabController,
            tabs: [
              for (final type in OpportunityType.values) Tab(text: type.label),
            ],
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _OpportunitiesTab(cubit: tryouts),
                _OpportunitiesTab(cubit: jobs),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One listing (try-outs or jobs). Kept alive so switching tabs doesn't lose
/// the search text or the scroll position.
class _OpportunitiesTab extends StatefulWidget {
  const _OpportunitiesTab({required this.cubit});

  final OpportunitiesCubit cubit;

  @override
  State<_OpportunitiesTab> createState() => _OpportunitiesTabState();
}

class _OpportunitiesTabState extends State<_OpportunitiesTab>
    with AutomaticKeepAliveClientMixin {
  final _searchController = TextEditingController();
  String _searchTerm = '';

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    if (!widget.cubit.state.hasLoaded) {
      widget.cubit.loadOpportunities();
    }
    _searchController.addListener(() {
      setState(() => _searchTerm = _searchController.text);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return BlocProvider<OpportunitiesCubit>.value(
      value: widget.cubit,
      child: Builder(builder: _buildListing),
    );
  }

  Widget _buildListing(BuildContext context) {
    return BlocConsumer<OpportunitiesCubit, OpportunitiesState>(
      listener: (context, state) {
        if (state.actionErrorMessage != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(state.actionErrorMessage!)),
          );
          context.read<OpportunitiesCubit>().dismissActionError();
        }
      },
      builder: (context, state) {
        final isCompany =
            context.read<AuthCubit>().state.user?.isCompany == true;
        return Scaffold(
          body: AsyncStateView(
            isLoading: state.isLoading,
            errorMessage: state.loadErrorMessage,
            onRetry: context.read<OpportunitiesCubit>().loadOpportunities,
            child: RefreshIndicator(
              onRefresh: context.read<OpportunitiesCubit>().loadOpportunities,
              child: Builder(
                builder: (context) {
                  // Saving and applying are athlete-only on the API, so a
                  // company account sees the listing without those actions.
                  final isAthlete =
                      context.read<AuthCubit>().state.user?.isCompany == false;
                  final isSearching = _searchTerm.trim().isNotEmpty;
                  final visibleOpportunities = filterOpportunities(
                    state.opportunities,
                    _searchTerm,
                  );
                  // While searching, the suggestions carousel is hidden — same
                  // rule as the web (`!isSearching && opportunities.length > 0`).
                  final showsSuggestions =
                      !isSearching && state.opportunities.isNotEmpty;
                  final showsEmptySearchMessage =
                      isSearching && visibleOpportunities.isEmpty;
                  final showsEmptyListMessage =
                      !isSearching && state.opportunities.isEmpty;
                  final headerCount = (showsSuggestions ? 1 : 0) +
                      (showsEmptySearchMessage ? 1 : 0) +
                      (showsEmptyListMessage ? 1 : 0);
                  final showsFooter = state.hasMore || state.isLoadingMore;
                  final itemCount = 1 +
                      headerCount +
                      visibleOpportunities.length +
                      (showsFooter ? 1 : 0);
                  return NotificationListener<ScrollNotification>(
                    onNotification: (notification) {
                      // Near the end of the list (not of the horizontal
                      // suggestions carousel inside it): fetch the next page.
                      if (notification.depth == 0 &&
                          notification.metrics.axis == Axis.vertical &&
                          notification.metrics.extentAfter < 400) {
                        widget.cubit.loadMore();
                      }
                      return false;
                    },
                    child: ListView.separated(
                    // Always scrollable, so pull-to-refresh also works while
                    // the first page is shorter than the screen.
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    itemCount: itemCount,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      if (showsFooter && index == itemCount - 1) {
                        return _LoadMoreFooter(
                          isLoading: state.isLoadingMore,
                          onPressed: widget.cubit.loadMore,
                        );
                      }
                      if (index == 0) {
                        return _OpportunitiesHeader(
                          controller: _searchController,
                          isAthlete: isAthlete,
                        );
                      }
                      var position = index - 1;
                      if (showsSuggestions) {
                        if (position == 0) {
                          return OpportunitySuggestionsCarousel(
                            opportunities: state.opportunities,
                            onOpenDetail: (opportunity) =>
                                showOpportunityDetailBound(
                              context,
                              opportunityId: opportunity.id,
                              canAct: isAthlete,
                            ),
                          );
                        }
                        position -= 1;
                      }
                      if (showsEmptySearchMessage) {
                        if (position == 0) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 24),
                            child: Text(
                              'Nenhuma oportunidade encontrada para '
                              '"${_searchController.text}".',
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          );
                        }
                        position -= 1;
                      }
                      if (showsEmptyListMessage) {
                        if (position == 0) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 24),
                            child: Text(
                              widget.cubit.type == OpportunityType.job
                                  ? 'Nenhuma vaga disponivel no momento.'
                                  : 'Nenhuma peneira disponivel no momento.',
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          );
                        }
                        position -= 1;
                      }
                      final opportunity = visibleOpportunities[position];
                      return OpportunityCard(
                        opportunity: opportunity,
                        isPending: state.pendingIds.contains(opportunity.id),
                        onOpenDetail: () => showOpportunityDetailBound(
                          context,
                          opportunityId: opportunity.id,
                          canAct: isAthlete,
                        ),
                        onToggleSaved: isAthlete
                            ? () => context
                                .read<OpportunitiesCubit>()
                                .toggleSaved(opportunityId: opportunity.id)
                            : null,
                        onToggleSubscription: isAthlete
                            ? () => context
                                .read<OpportunitiesCubit>()
                                .toggleSubscription(
                                  opportunityId: opportunity.id,
                                )
                            : null,
                      );
                    },
                  ),
                  );
                },
              ),
            ),
          ),
          floatingActionButton: isCompany
              ? FloatingActionButton(
                  tooltip: widget.cubit.type == OpportunityType.job
                      ? 'Publicar vaga'
                      : 'Criar peneira',
                  onPressed: () => showCreateOpportunitySheet(context),
                  child: const Icon(Icons.add),
                )
              : null,
        );
      },
    );
  }
}

/// Search field plus the "Minhas candidaturas" / "Oportunidades salvas"
/// entries — the mobile counterpart of the web's `OpportunitySearch` +
/// `HorizontalMenuOpportunity`, both athlete-only navigation shortcuts.
class _OpportunitiesHeader extends StatelessWidget {
  const _OpportunitiesHeader({
    required this.controller,
    required this.isAthlete,
  });

  final TextEditingController controller;
  final bool isAthlete;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: controller,
          decoration: const InputDecoration(
            hintText: 'Buscar oportunidades...',
            prefixIcon: Icon(Icons.search),
          ),
        ),
        if (isAthlete) ...[
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                OutlinedButton.icon(
                  onPressed: () => context.push('/opportunities/applications'),
                  icon: const Icon(Icons.how_to_reg_outlined, size: 18),
                  label: const Text('Minhas candidaturas'),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: () => context.push('/opportunities/saved'),
                  icon: const Icon(Icons.bookmark_outline, size: 18),
                  label: const Text('Oportunidades salvas'),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// End of the listing: a spinner while the next page loads, otherwise a button
/// (covers lists that don't fill the screen, where there is nothing to scroll).
class _LoadMoreFooter extends StatelessWidget {
  const _LoadMoreFooter({required this.isLoading, required this.onPressed});

  final bool isLoading;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Center(
        child: isLoading
            ? const SizedBox.square(
                dimension: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : TextButton(
                onPressed: onPressed,
                child: const Text('Carregar mais'),
              ),
      ),
    );
  }
}
