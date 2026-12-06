import 'package:flutter/material.dart';

/// Asks for the new text of a comment. Returns the trimmed text, or null when
/// cancelled. [onSave] runs the update and returns whether it worked, so the
/// dialog stays open (with the typed text) when it fails.
Future<void> showCommentEditDialog(
  BuildContext context, {
  required String initialText,
  required Future<bool> Function(String text) onSave,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) =>
        _CommentEditDialog(initialText: initialText, onSave: onSave),
  );
}

class _CommentEditDialog extends StatefulWidget {
  const _CommentEditDialog({required this.initialText, required this.onSave});

  final String initialText;
  final Future<bool> Function(String text) onSave;

  @override
  State<_CommentEditDialog> createState() => _CommentEditDialogState();
}

class _CommentEditDialogState extends State<_CommentEditDialog> {
  late final TextEditingController _controller;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialText);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _saving) {
      return;
    }
    setState(() => _saving = true);
    final ok = await widget.onSave(text);
    if (!mounted) {
      return;
    }
    if (ok) {
      Navigator.of(context).pop();
    } else {
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Editar comentario'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        minLines: 1,
        maxLines: 5,
        decoration: const InputDecoration(hintText: 'Escreva um comentario...'),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: const Text('Salvar'),
        ),
      ],
    );
  }
}
