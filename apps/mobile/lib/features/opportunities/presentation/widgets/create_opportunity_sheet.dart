import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/opportunity.dart';
import '../cubit/opportunities_cubit.dart';

typedef OpportunityFormSubmit = Future<bool> Function({
  required String title,
  required String description,
  required String location,
  required DateTime dateEnd,
  required List<String> skills,
});

/// Opens [CreateOpportunitySheet] in creation mode, re-providing the cubit the
/// modal route needs (modal routes are not descendants of the session-scoped
/// providers).
Future<void> showCreateOpportunitySheet(BuildContext context) {
  final cubit = context.read<OpportunitiesCubit>();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => BlocProvider.value(
      value: cubit,
      child: const CreateOpportunitySheet(),
    ),
  );
}

/// Opens [CreateOpportunitySheet] pre-filled with [opportunity] so the owning
/// company can edit it (`PUT /opportunities/update/{companyId}/{opportunityId}`).
Future<void> showEditOpportunitySheet(
  BuildContext context, {
  required Opportunity opportunity,
  required OpportunityFormSubmit onSubmit,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => CreateOpportunitySheet(
      initialOpportunity: opportunity,
      onSubmit: onSubmit,
    ),
  );
}

/// Company-only form to publish a new opportunity or edit an existing one.
/// The company id itself is never passed in here: the repository resolves it
/// from the signed-in session.
class CreateOpportunitySheet extends StatefulWidget {
  const CreateOpportunitySheet({
    this.initialOpportunity,
    this.onSubmit,
    super.key,
  });

  final Opportunity? initialOpportunity;
  final OpportunityFormSubmit? onSubmit;

  @override
  State<CreateOpportunitySheet> createState() => _CreateOpportunitySheetState();
}

class _CreateOpportunitySheetState extends State<CreateOpportunitySheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _locationController;
  late final TextEditingController _skillsController;
  late DateTime _dateEnd;
  bool _isSubmitting = false;

  bool get _isEditing => widget.initialOpportunity != null;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialOpportunity;
    _titleController = TextEditingController(text: initial?.title ?? '');
    _descriptionController =
        TextEditingController(text: initial?.description ?? '');
    _locationController = TextEditingController(text: initial?.location ?? '');
    _skillsController = TextEditingController(
      text: initial?.skills.join(', ') ?? '',
    );
    _dateEnd = initial?.dateEnd ?? DateTime.now().add(const Duration(days: 30));
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _locationController.dispose();
    _skillsController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final firstDate = _dateEnd.isBefore(today) ? _dateEnd : today;
    final lastDate = DateTime(today.year + 2, today.month, today.day);
    final value = await showDatePicker(
      context: context,
      initialDate: _dateEnd.isAfter(lastDate) ? lastDate : _dateEnd,
      firstDate: firstDate,
      lastDate: lastDate,
    );
    if (value != null) {
      setState(() => _dateEnd = value);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final title = _titleController.text.trim();
    final description = _descriptionController.text.trim();
    final location = _locationController.text.trim();
    final skills = _skillsController.text
        .split(',')
        .map((skill) => skill.trim())
        .where((skill) => skill.isNotEmpty)
        .toList();

    final customSubmit = widget.onSubmit;
    if (customSubmit != null) {
      setState(() => _isSubmitting = true);
      final succeeded = await customSubmit(
        title: title,
        description: description,
        location: location,
        dateEnd: _dateEnd,
        skills: skills,
      );
      if (!mounted) {
        return;
      }
      setState(() => _isSubmitting = false);
      if (succeeded) {
        Navigator.of(context).pop();
      }
      return;
    }

    final cubit = context.read<OpportunitiesCubit>();
    await cubit.createOpportunity(
      title: title,
      description: description,
      location: location,
      dateEnd: _dateEnd,
      skills: skills,
    );

    if (!mounted) {
      return;
    }
    if (cubit.state.actionErrorMessage == null) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSubmitting = widget.onSubmit != null
        ? _isSubmitting
        : context.select<OpportunitiesCubit, bool>(
            (cubit) => cubit.state.isSubmitting,
          );

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _isEditing ? 'Editar oportunidade' : 'Criar oportunidade',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _titleController,
                enabled: !isSubmitting,
                decoration: const InputDecoration(labelText: 'Titulo'),
                validator: _required,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descriptionController,
                minLines: 3,
                maxLines: 6,
                enabled: !isSubmitting,
                decoration: const InputDecoration(labelText: 'Descricao'),
                validator: _required,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _locationController,
                enabled: !isSubmitting,
                decoration: const InputDecoration(labelText: 'Local'),
                validator: _required,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _skillsController,
                enabled: !isSubmitting,
                decoration: const InputDecoration(
                  labelText: 'Habilidades',
                  hintText: 'Velocidade, Passe, Marketing',
                ),
                validator: _required,
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: isSubmitting ? null : _pickDate,
                icon: const Icon(Icons.calendar_today_outlined),
                label: Text(
                  'Encerra em ${_dateEnd.day.toString().padLeft(2, '0')}/'
                  '${_dateEnd.month.toString().padLeft(2, '0')}/'
                  '${_dateEnd.year}',
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: isSubmitting ? null : _submit,
                child: isSubmitting
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        _isEditing
                            ? 'Salvar alteracoes'
                            : 'Publicar oportunidade',
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String? _required(String? value) {
    return value == null || value.trim().isEmpty ? 'Campo obrigatorio.' : null;
  }
}
