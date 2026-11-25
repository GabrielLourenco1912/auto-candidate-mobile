import 'package:flutter/material.dart';

import '../api/client.dart';
import 'components.dart';

class EditorPage extends StatefulWidget {
  const EditorPage({
    super.key,
    required this.title,
    required this.onSave,
    required this.fields,
    this.saveLabel = 'Salvar',
    this.onAddAnother,
    this.before,
  });

  final String title;
  final String saveLabel;
  final Future<void> Function() onSave;
  final List<Widget> fields;
  final VoidCallback? onAddAnother;
  final Widget? before;

  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> {
  final _form = GlobalKey<FormState>();
  bool _saving = false;
  Object? _error;

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave();
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _another() {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    try {
      widget.onAddAnother!();
    } catch (error) {
      setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Form(
        key: _form,
        child: IgnorePointer(
          ignoring: _saving,
          child: ContentScroll(
            maxWidth: 620,
            keepChildrenMounted: true,
            children: [
              if (widget.before != null) ...[
                widget.before!,
                const SizedBox(height: 16),
              ],
              for (final field in widget.fields)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: field,
                ),
              if (_error != null) ...[
                FailureNotice(error: _error!),
                const SizedBox(height: 16),
              ],
              FilledButton(
                onPressed: _saving ? null : _save,
                child: Text(_saving ? 'Salvando…' : widget.saveLabel),
              ),
              if (widget.onAddAnother != null)
                TextButton(
                  onPressed: _saving ? null : _another,
                  child: const Text('Adicionar outra vaga'),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class InputField extends StatelessWidget {
  const InputField({
    super.key,
    required this.label,
    required this.controller,
    this.required = false,
    this.limit,
    this.lines = 1,
    this.hint,
    this.keyboard,
    this.validator,
  });

  final String label;
  final TextEditingController controller;
  final bool required;
  final int? limit;
  final int lines;
  final String? hint;
  final TextInputType? keyboard;
  final String? Function(String?)? validator;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controller,
    minLines: lines,
    maxLines: lines == 1 ? 1 : lines + 3,
    keyboardType:
        keyboard ?? (lines > 1 ? TextInputType.multiline : TextInputType.text),
    textCapitalization: keyboard == null
        ? TextCapitalization.sentences
        : TextCapitalization.none,
    decoration: InputDecoration(labelText: label, hintText: hint),
    validator: (value) {
      final text = nonEmpty(value);
      if (required && text == null) return 'Preencha este campo.';
      if (limit != null && text != null && text.length > limit!) {
        return 'Use até $limit caracteres.';
      }
      return validator?.call(text);
    },
  );
}

class DateInput extends StatelessWidget {
  const DateInput({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.required = false,
  });

  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final bool required;

  @override
  Widget build(BuildContext context) => FormField<DateTime>(
    key: ValueKey(value),
    initialValue: value,
    validator: (date) =>
        required && date == null ? 'Selecione uma data.' : null,
    builder: (field) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  alignment: Alignment.centerLeft,
                ),
                icon: const Icon(Icons.calendar_today_outlined, size: 18),
                label: Text(
                  value == null
                      ? label
                      : '$label · ${formatDate(context, value!)}',
                ),
                onPressed: () async {
                  FocusScope.of(context).unfocus();
                  final date = await showDatePicker(
                    context: context,
                    useRootNavigator: false,
                    initialDate: value ?? DateTime.now(),
                    firstDate: value != null && value!.year < 1900
                        ? value!
                        : DateTime(1900),
                    lastDate: value != null && value!.year > 2199
                        ? value!
                        : DateTime(2199, 12, 31),
                    helpText: label,
                  );
                  if (date != null && context.mounted) onChanged(date);
                },
              ),
            ),
            if (value != null && !required)
              IconButton(
                onPressed: () => onChanged(null),
                tooltip: 'Limpar $label',
                icon: const Icon(Icons.close),
              ),
          ],
        ),
        if (field.hasError)
          Padding(
            padding: const EdgeInsets.only(left: 16, top: 5),
            child: Text(
              field.errorText!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
      ],
    ),
  );
}

String? validateEmail(String? value) {
  if (value == null) return null;
  return RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value)
      ? null
      : 'Digite um e-mail válido.';
}

String? validateLink(String? value) => value != null && !isWebLink(value)
    ? 'Use um link que comece com http:// ou https://.'
    : null;

void validatePeriod(DateTime? start, DateTime? end, String message) {
  if (start != null && end != null && end.isBefore(start)) {
    throw ApiException(message);
  }
}
