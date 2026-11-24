import 'dart:async';

import 'package:dartz/dartz.dart' hide State;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_alert_strip.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/automation/domain/entities/flow.dart';
import 'package:synapse/features/automation/domain/params/preset_params.dart';
import 'package:synapse/features/automation/domain/rules/preset_rules.dart';

/// **Save as preset** on a flow's row (Synapse team only): the library key and names; the server copies the flow's
/// saved steps with their messages, tags and the rules that enter it. Returns the stored version, or null.
Future<int?> showSavePresetDialog(
  BuildContext context, {
  required FlowEntity flow,
  required Future<Either<Failure, int>> Function(SavePresetParams p) save,
}) => showAppDialog<int>(
  context,
  builder: (_) => _SavePresetDialog(flow: flow, save: save),
);

class _SavePresetDialog extends StatefulWidget {
  const _SavePresetDialog({required this.flow, required this.save});

  final FlowEntity flow;
  final Future<Either<Failure, int>> Function(SavePresetParams p) save;

  @override
  State<_SavePresetDialog> createState() => _SavePresetDialogState();
}

class _SavePresetDialogState extends State<_SavePresetDialog> {
  late final TextEditingController _key = TextEditingController(
    text: PresetRules.keyFrom(widget.flow.key),
  );
  late final TextEditingController _nameEn = TextEditingController(text: widget.flow.nameEn ?? '');
  late final TextEditingController _nameAr = TextEditingController(text: widget.flow.nameAr ?? '');
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _key.dispose();
    _nameEn.dispose();
    _nameAr.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final Either<Failure, int> r = await widget.save(
      SavePresetParams(
        flowId: widget.flow.id,
        key: _key.text.trim(),
        nameEn: _nameEn.text,
        nameAr: _nameAr.text,
      ),
    );
    if (!mounted) {
      return;
    }
    r.fold(
      (Failure f) => setState(() {
        _busy = false;
        _error = f.messageKey;
      }),
      (int version) => Navigator.of(context).pop(version),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool keyOk = PresetRules.validKey(_key.text);
    return AppDialog(
      title: AutomationStrings.presetsSaveTitle.tr(
        args: <String>[widget.flow.nameIn(context.locale.languageCode)],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSizes.s12,
        children: <Widget>[
          Text(AutomationStrings.presetsSaveDesc.tr()),
          AppTextField(
            key: const ValueKey<String>('preset_save_key'),
            controller: _key,
            label: AutomationStrings.presetsKey.tr(),
            help: AutomationStrings.presetsKeyHelp.tr(),
            errorText: keyOk ? null : AutomationStrings.presetsKeyBad.tr(),
            maxLength: 61,
            ltr: true,
            autofocus: true,
            onChanged: (_) => setState(() {}),
          ),
          AppTextField(
            controller: _nameEn,
            label: AutomationStrings.presetsNameEn.tr(),
            help: AutomationStrings.presetsNameEnHelp.tr(),
            maxLength: 120,
            ltr: true,
          ),
          AppTextField(
            controller: _nameAr,
            label: AutomationStrings.presetsNameAr.tr(),
            help: AutomationStrings.presetsNameArHelp.tr(),
            maxLength: 120,
          ),
          if (_error != null) AppAlertStrip(message: _error!.tr(), tone: AppAlertTone.danger),
        ],
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('preset_save_confirm'),
          label: AutomationStrings.presetsSave.tr(),
          isLoading: _busy,
          onPressed: keyOk && !_busy ? () => unawaited(_save()) : null,
          disabledReason: AutomationStrings.presetsSaveWhy.tr(),
        ),
      ],
    );
  }
}
