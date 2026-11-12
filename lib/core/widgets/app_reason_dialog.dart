import 'package:flutter/material.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_text_field.dart';

/// Asks for a reason before a sensitive change: one of [presets], or 1 to 200 characters typed.
/// Confirm stays disabled until one of those holds. Returns the reason, or null when cancelled.
Future<String?> showAppReasonDialog(
  BuildContext context, {
  required String title,
  required List<String> presets,
  required String confirmLabel,
  required String cancelLabel,
  required String typedLabel,
  String? body,
}) {
  return showDialog<String>(
    context: context,
    barrierColor: context.colors.scrim,
    builder: (BuildContext dialogContext) => _ReasonDialog(
      title: title,
      presets: presets,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
      typedLabel: typedLabel,
      body: body,
    ),
  );
}

class _ReasonDialog extends StatefulWidget {
  const _ReasonDialog({
    required this.title,
    required this.presets,
    required this.confirmLabel,
    required this.cancelLabel,
    required this.typedLabel,
    this.body,
  });

  final String title;
  final List<String> presets;
  final String confirmLabel;
  final String cancelLabel;
  final String typedLabel;
  final String? body;

  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  static const int _maxLength = 200;
  final TextEditingController _typed = TextEditingController();
  String? _preset;

  @override
  void initState() {
    super.initState();
    _typed.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  /// The reason to return, or null while none is valid.
  String? get _reason {
    if (_preset != null) {
      return _preset;
    }
    final String text = _typed.text.trim();
    return text.isEmpty || text.length > _maxLength ? null : text;
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final String? reason = _reason;
    return AppDialog(
      title: widget.title,
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSizes.s12,
        children: <Widget>[
          if (widget.body != null)
            Text(widget.body!, style: context.type.body.copyWith(color: c.textSecondary)),
          Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            children: <Widget>[
              for (final String p in widget.presets)
                AppChip(
                  key: ValueKey<String>('reason_$p'),
                  label: p,
                  selected: _preset == p,
                  onPressed: () => setState(() => _preset = _preset == p ? null : p),
                ),
            ],
          ),
          AppTextField(
            key: const ValueKey<String>('reason_typed'),
            controller: _typed,
            label: widget.typedLabel,
            maxLength: _maxLength,
            onChanged: (String _) => setState(() => _preset = null),
          ),
        ],
      ),
      actions: <Widget>[
        AppButton(
          label: widget.cancelLabel,
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('reason_confirm'),
          label: widget.confirmLabel,
          variant: AppButtonVariant.danger,
          autofocus: true,
          onPressed: reason == null ? null : () => Navigator.of(context).pop(reason),
        ),
      ],
    );
  }
}
