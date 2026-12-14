import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/opportunity.dart';
import '../../domain/repositories/opportunity_repository.dart';
import 'edit_opportunity_sheet.dart';
import 'opportunity_subscribers_sheet.dart';

/// What the company that owns an opportunity can do from its detail sheet:
/// see who applied, edit it, or delete it (the web's `OpportunitySubscribers`,
/// `EditOpportunity` and delete confirmation).
///
/// [onChanged] runs after an edit or a delete went through, so the list behind
/// the sheet reloads; the detail sheet closes itself in both cases.
class OpportunityOwnerActions extends StatelessWidget {
  const OpportunityOwnerActions({
    required this.opportunity,
    this.onChanged,
    super.key,
  });

  final Opportunity opportunity;
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        OutlinedButton.icon(
          onPressed: () => showOpportunitySubscribersSheet(
            context,
            opportunity: opportunity,
          ),
          icon: const Icon(Icons.groups_outlined, size: 18),
          label: Text('Inscritos (${opportunity.subscribersCount})'),
        ),
        OutlinedButton.icon(
          onPressed: () => _edit(context),
          icon: const Icon(Icons.edit_outlined, size: 18),
          label: const Text('Editar'),
        ),
        OutlinedButton.icon(
          onPressed: () => _delete(context),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.destructive,
          ),
          icon: const Icon(Icons.delete_outline, size: 18),
          label: const Text('Excluir'),
        ),
      ],
    );
  }

  Future<void> _edit(BuildContext context) async {
    final saved = await showEditOpportunitySheet(
      context,
      opportunity: opportunity,
    );
    if (!saved || !context.mounted) {
      return;
    }
    Navigator.of(context).pop();
    onChanged?.call();
  }

  Future<void> _delete(BuildContext context) async {
    final repository = context.read<OpportunityRepository>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Excluir oportunidade?'),
        content: Text(
          '"${opportunity.title}" sera removida e os candidatos deixam de '
          've-la. Esta acao nao pode ser desfeita.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.destructive,
            ),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      return;
    }
    try {
      await repository.deleteOpportunity(opportunityId: opportunity.id);
    } on AppException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
      return;
    }
    navigator.pop();
    onChanged?.call();
  }
}
