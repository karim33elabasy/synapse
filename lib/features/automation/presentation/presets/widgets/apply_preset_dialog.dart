import 'dart:async';

import 'package:dartz/dartz.dart' hide State;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_alert_strip.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/features/automation/domain/entities/preset.dart';

/// **Apply to this clinic** (ui-contract "Presets"): shows what will be created and what already exists (tags
/// reused, keys taken, services missing), then applies. Returns what was made, or null when cancelled.
Future<PresetApplied?> showApplyPresetDialog(
  BuildContext context, {
  required Preset preset,
  required Future<Either<Failure, PresetPreview>> Function() preview,
  required Future<Either<Failure, PresetApplied>> Function() apply,
}) => showAppDialog<PresetApplied>(
  context,
  builder: (_) => _ApplyPresetDialog(preset: preset, preview: preview, apply: apply),
);

class _ApplyPresetDialog extends StatefulWidget {
  const _ApplyPresetDialog({required this.preset, required this.preview, required this.apply});

  final Preset preset;
  final Future<Either<Failure, PresetPreview>> Function() preview;
  final Future<Either<Failure, PresetApplied>> Function() apply;

  @override
  State<_ApplyPresetDialog> createState() => _ApplyPresetDialogState();
}

class _ApplyPresetDialogState extends State<_ApplyPresetDialog> {
  PresetPreview? _preview;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final Either<Failure, PresetPreview> r = await widget.preview();
    if (mounted) {
      setState(
        () => r.fold((Failure f) => _error = f.messageKey, (PresetPreview p) => _preview = p),
      );
    }
  }

  Future<void> _apply() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final Either<Failure, PresetApplied> r = await widget.apply();
    if (!mounted) {
      return;
    }
    r.fold(
      (Failure f) => setState(() {
        _busy = false;
        _error = f.messageKey;
      }),
      (PresetApplied a) => Navigator.of(context).pop(a),
    );
  }

  @override
  Widget build(BuildContext context) {
    final PresetPreview? p = _preview;
    final AppTypography t = context.type;
    final String lang = context.locale.languageCode;
    String list(List<String> items) =>
        items.isEmpty ? AutomationStrings.presetsNone.tr() : items.join(lang == 'ar' ? '، ' : ', ');
    Widget line(String key, List<String> items) =>
        Text(key.tr(args: <String>[list(items)]), style: t.body);
    return AppDialog(
      title: AutomationStrings.presetsApplyTitle.tr(args: <String>[widget.preset.nameIn(lang)]),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSizes.s8,
        children: <Widget>[
          if (widget.preset.draftWording)
            AppAlertStrip(
              message: AutomationStrings.presetsDraftWordingTip.tr(),
              tone: AppAlertTone.warning,
            ),
          Text(AutomationStrings.presetsWillCreate.tr(), style: t.bodyStrong),
          if (p == null && _error == null)
            Text(AutomationStrings.presetsReading.tr(), style: t.body),
          if (p != null) ...<Widget>[
            line(AutomationStrings.presetsCreateFlows, p.flows),
            line(AutomationStrings.presetsCreateRules, p.rules),
            line(AutomationStrings.presetsCreateTemplates, p.templates),
            line(AutomationStrings.presetsCreateTags, p.newTags),
            if (p.reusedTags.isNotEmpty) line(AutomationStrings.presetsReuseTags, p.reusedTags),
            if (p.keysTaken.isNotEmpty) line(AutomationStrings.presetsKeysTaken, p.keysTaken),
            if (p.itemsMissing.isNotEmpty)
              AppAlertStrip(
                message: AutomationStrings.presetsItemsMissing.tr(
                  args: <String>[list(p.itemsMissing)],
                ),
                tone: AppAlertTone.warning,
              ),
          ],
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
          key: const ValueKey<String>('preset_apply_confirm'),
          label: AutomationStrings.presetsApplyConfirm.tr(),
          isLoading: _busy,
          onPressed: p == null || _busy ? null : () => unawaited(_apply()),
          disabledReason: AutomationStrings.presetsApplyWait.tr(),
        ),
      ],
    );
  }
}
