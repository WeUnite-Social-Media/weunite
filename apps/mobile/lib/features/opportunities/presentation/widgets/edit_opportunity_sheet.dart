import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/opportunity.dart';
import '../../domain/repositories/opportunity_repository.dart';

/// Opens [EditOpportunitySheet] for an opportunity of the signed-in company.
/// Resolves to `true` when it was saved (so the caller reloads its list).
Future<bool> showEditOpportunitySheet(
  BuildContext context, {
  required Opportunity opportunity,
}) async {
  final repository = context.read<OpportunityRepository>();
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (_) => EditOpportunitySheet(
      repository: repository,
      opportunity: opportunity,
    ),
  );
  return saved ?? false;
}

/// Company-only form to edit a published opportunity
/// (`PUT /opportunities/update/{companyId}/{opportunityId}`), the counterpart
/// of the web `EditOpportunity`. The company id is resolved from the signed-in
/// session by the repository, and the API refuses anyone who is not the owner.
class EditOpportunitySheet extends StatefulWidget {
  const EditOpportunitySheet({
    required this.repository,
    required this.opportunity,
    super.key,
  });

  final OpportunityRepository repository;
  final Opportunity opportunity;

  @override
  State<EditOpportunitySheet> createState() => _EditOpportunitySheetState();
}

class _EditOpportunitySheetState extends State<EditOpportunitySheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _locationController;
  late final TextEditingController _skillsController;
  late DateTime _dateEnd;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final opportunity = widget.opportunity;
    _titleController = TextEditingController(text: opportunity.title);
    _descriptionController =
        TextEditingController(text: opportunity.description ?? '');
    _locationController = TextEditingController(text: opportunity.location ?? '');
    _skillsController =
        TextEditingController(text: opportunity.skills.join(', '));
    _dateEnd = opportunity.dateEnd;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _locationController.dispose();
    _skillsController.dispose();
    super.dispose();
  }

  DateTime get _today {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  Future<void> _pickDate() async {
    final today = _today;
    final value = await showDatePicker(
      context: context,
      initialDate: _dateEnd.isBefore(today) ? today : _dateEnd,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365 * 2)),
    );
    if (value != null) {
      setState(() => _dateEnd = value);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    final day = DateTime(_dateEnd.year, _dateEnd.month, _dateEnd.day);
    if (day.isBefore(_today)) {
      setState(
        () => _errorMessage =
            'A data de encerramento nao pode estar no passado. Escolha outra.',
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });
    try {
      await widget.repository.updateOpportunity(
        opportunityId: widget.opportunity.id,
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        location: _locationController.text.trim(),
        dateEnd: _dateEnd,
        skills: _skillsController.text
            .split(',')
            .map((skill) => skill.trim())
            .where((skill) => skill.isNotEmpty)
            .toList(),
      );
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(true);
    } on AppException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isSubmitting = false;
        _errorMessage = error.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isJob = widget.opportunity.type == OpportunityType.job;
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
                isJob ? 'Editar vaga' : 'Editar oportunidade',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _titleController,
                enabled: !_isSubmitting,
                decoration: const InputDecoration(labelText: 'Titulo'),
                validator: _required,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descriptionController,
                minLines: 3,
                maxLines: 6,
                enabled: !_isSubmitting,
                decoration: const InputDecoration(labelText: 'Descricao'),
                validator: _required,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _locationController,
                enabled: !_isSubmitting,
                decoration: const InputDecoration(labelText: 'Local'),
                validator: _required,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _skillsController,
                enabled: !_isSubmitting,
                decoration: const InputDecoration(
                  labelText: 'Habilidades',
                  hintText: 'Separe por virgula',
                ),
                validator: _required,
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _isSubmitting ? null : _pickDate,
                icon: const Icon(Icons.calendar_today_outlined),
                label: Text(
                  'Encerra em ${_dateEnd.day.toString().padLeft(2, '0')}/'
                  '${_dateEnd.month.toString().padLeft(2, '0')}/'
                  '${_dateEnd.year}',
                ),
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 12),
                Text(
                  _errorMessage!,
                  style: const TextStyle(color: AppColors.destructive),
                ),
              ],
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _isSubmitting ? null : _submit,
                child: _isSubmitting
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Salvar alteracoes'),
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
