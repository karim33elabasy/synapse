import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_text_field.dart';

/// Asks for one name (rename an item, add a diagnosis, name "Other"). [onSave] returns the failure
/// to show under the field, or null to close. Returns true when something was saved.
Future<bool> showNameDialog(
  BuildContext context, {
  required String title,
  required String label,
  required Future<Failure?> Function(String name) onSave,
  String initial = '',
  String? help,
}) async {
  final bool? saved = await showAppDialog<bool>(
    context,
    builder: (_) =>
        _NameDialog(title: title, label: label, help: help, initial: initial, onSave: onSave),
  );
  return saved ?? false;
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({
    required this.title,
    required this.label,
    required this.help,
    required this.initial,
    required this.onSave,
  });

  final String title;
  final String label;
  final String? help;
  final String initial;
  final Future<Failure?> Function(String name) onSave;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final TextEditingController _text = TextEditingController(text: widget.initial);
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    final Failure? f = await widget.onSave(_text.text);
    if (!mounted) {
      return;
    }
    if (f == null) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _busy = false;
      _error = f.messageKey.tr();
    });
  }

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: widget.title,
      body: AppTextField(
        key: const ValueKey<String>('name_dialog_field'),
        controller: _text,
        label: widget.label,
        help: widget.help,
        autofocus: true,
        maxLength: 80,
        errorText: _error,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _save(),
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(false),
        ),
        AppButton(
          key: const ValueKey<String>('name_dialog_save'),
          label: CommonStrings.save.tr(),
          isLoading: _busy,
          onPressed: _save,
        ),
      ],
    );
  }
}
