import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../cubit/opportunities_cubit.dart';
import 'create_opportunity_sheet.dart';
import 'opportunity_card.dart';

/// Opens the opportunity detail bound to [OpportunitiesCubit]: the sheet
/// rebuilds from the cubit state, so saving, applying or editing inside it
/// updates the buttons (and the card behind it) right away.
Future<void> showOpportunityDetailBound(
  BuildContext context, {
  required int opportunityId,
  required bool canAct,
}) {
  final cubit = context.read<OpportunitiesCubit>();
  final currentUser = context.read<AuthCubit>().state.user;
  final router = GoRouter.of(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => BlocProvider.value(
      value: cubit,
      child: BlocBuilder<OpportunitiesCubit, OpportunitiesState>(
        builder: (context, state) {
          final opportunity = state.opportunities
              .where((item) => item.id == opportunityId)
              .firstOrNull;
          if (opportunity == null) {
            return const SizedBox.shrink();
          }
          final isOwner = currentUser?.isCompany == true &&
              opportunity.companyId != null &&
              opportunity.companyId == currentUser?.id;
          return OpportunityDetailSheet(
            opportunity: opportunity,
            isPending: state.pendingIds.contains(opportunityId),
            onToggleSaved: canAct
                ? () => context
                    .read<OpportunitiesCubit>()
                    .toggleSaved(opportunityId: opportunityId)
                : null,
            onToggleSubscription: canAct
                ? () => context
                    .read<OpportunitiesCubit>()
                    .toggleSubscription(opportunityId: opportunityId)
                : null,
            onViewCandidates: isOwner
                ? () {
                    Navigator.of(sheetContext).pop();
                    router.push('/opportunities/$opportunityId/candidates');
                  }
                : null,
            onEdit: isOwner
                ? () => showEditOpportunitySheet(
                      context,
                      opportunity: opportunity,
                      onSubmit: ({
                        required title,
                        required description,
                        required location,
                        required dateEnd,
                        required skills,
                      }) =>
                          cubit.updateOpportunity(
                        opportunityId: opportunityId,
                        title: title,
                        description: description,
                        location: location,
                        dateEnd: dateEnd,
                        skills: skills,
                      ),
                    )
                : null,
            onDelete: isOwner
                ? () async {
                    final confirmed = await confirmDeleteOpportunity(context);
                    if (!confirmed) {
                      return;
                    }
                    final deleted = await cubit.deleteOpportunity(
                      opportunityId: opportunityId,
                    );
                    if (deleted && sheetContext.mounted) {
                      Navigator.of(sheetContext).pop();
                    }
                  }
                : null,
          );
        },
      ),
    ),
  );
}
