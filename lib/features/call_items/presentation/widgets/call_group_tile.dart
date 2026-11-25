import 'dart:async';
import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/desk_strings.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/strings/task_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/call_items/domain/call_grouping.dart';
import 'package:synapse/features/call_items/domain/call_item.dart';
import 'package:url_launcher/url_launcher.dart';

/// One patient's call about an absence (specs/011 US3): the phones, what changed, the line to read
/// and the new price, and one button per outcome.
class CallGroupTile extends StatelessWidget {
  const CallGroupTile({
    required this.group,
    required this.words,
    required this.onMark,
    this.busy = false,
    this.whatsapp = false,
    super.key,
  });

  final CallGroup group;
  final CallWords words;

  /// Null: the member cannot mark calls (the row is read only).
  final ValueChanged<CallMark>? onMark;
  final bool busy;

  /// The clinic set its WhatsApp number: offer the prepared message.
  final bool whatsapp;

  /// A phone or a tablet can place the call itself; a PC copies the number.
  static bool get _canDial =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> _phone(BuildContext context, String phone) async {
    if (_canDial) {
      await launchUrl(Uri(scheme: 'tel', path: phone));
      return;
    }
    await Clipboard.setData(ClipboardData(text: phone));
    if (context.mounted) {
      AppToast.show(context, message: DeskStrings.deskCallCopied.tr(), tone: AppTone.success);
    }
  }

  Future<void> _wrong(BuildContext context) async {
    final bool ok = await showAppConfirm(
      context,
      title: TaskStrings.callWrongNumber.tr(),
      body: TaskStrings.callWrongNumberAsk.tr(args: <String>[group.patientName]),
      confirmLabel: TaskStrings.callWrongNumberYes.tr(),
      cancelLabel: CommonStrings.cancel.tr(),
      danger: true,
    );
    if (ok) {
      onMark?.call(CallMark.wrongNumber);
    }
  }

  (String, AppTone) _look() => switch (group.state) {
    CallGroupState.toCall => (TaskStrings.callStateToCall.tr(), AppTone.warning),
    CallGroupState.noAnswer => (
      TaskStrings.callNoAnswerN.tr(args: <String>['${group.noAnswers}']),
      AppTone.warning,
    ),
    CallGroupState.couldNotReach => (TaskStrings.callCouldNotReach.tr(), AppTone.danger),
    CallGroupState.told => (DoctorsStrings.dayTold.tr(), AppTone.success),
    CallGroupState.wrongNumber => (TaskStrings.callWrongNumber.tr(), AppTone.danger),
    CallGroupState.notNeeded => (TaskStrings.callStateNotNeeded.tr(), AppTone.neutral),
  };

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final (String, AppTone) look = _look();
    final String? price = CallGrouping.priceText(group, words);
    final bool open = group.canMark && onMark != null;
    final String k = group.key;
    return Container(
      key: ValueKey<String>('call_group_$k'),
      padding: const EdgeInsets.all(AppSizes.s12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppSizes.rMd),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          Row(
            spacing: AppSizes.s8,
            children: <Widget>[
              Expanded(
                child: Text(
                  group.patientName,
                  style: context.type.bodyStrong.copyWith(color: c.textPrimary),
                ),
              ),
              AppStatusChip(
                key: ValueKey<String>('call_group_state_$k'),
                label: look.$1,
                tone: look.$2,
              ),
            ],
          ),
          if (group.phones.isEmpty)
            Text(
              DeskStrings.deskCallNoPhone.tr(),
              style: context.type.caption.copyWith(color: c.warning),
            )
          else
            Wrap(
              spacing: AppSizes.s8,
              runSpacing: AppSizes.s4,
              children: <Widget>[
                for (final String p in group.phones)
                  Directionality(
                    textDirection: ui.TextDirection.ltr,
                    child: AppButton(
                      key: ValueKey<String>('call_group_phone_${k}_$p'),
                      label: p,
                      icon: _canDial ? AppIcons.phone : AppIcons.copy,
                      variant: AppButtonVariant.ghost,
                      onPressed: () => unawaited(_phone(context, p)),
                    ),
                  ),
              ],
            ),
          Text(
            CallGrouping.changeText(group, words),
            key: ValueKey<String>('call_group_change_$k'),
            style: context.type.body.copyWith(color: c.textPrimary),
          ),
          if (price != null)
            Text(
              price,
              key: ValueKey<String>('call_group_price_$k'),
              style: context.type.bodyStrong.copyWith(color: c.warning),
            ),
          if (open)
            Container(
              padding: const EdgeInsets.all(AppSizes.s8),
              decoration: BoxDecoration(
                color: c.surfaceSunken,
                borderRadius: BorderRadius.circular(AppSizes.rMd),
              ),
              child: Text(
                CallGrouping.script(group, words),
                key: ValueKey<String>('call_group_script_$k'),
                style: context.type.body.copyWith(color: c.textSecondary),
              ),
            ),
          if (open) _Buttons(tile: this, onWrong: () => unawaited(_wrong(context))),
        ],
      ),
    );
  }
}

class _Buttons extends StatelessWidget {
  const _Buttons({required this.tile, required this.onWrong});

  final CallGroupTile tile;
  final VoidCallback onWrong;

  @override
  Widget build(BuildContext context) {
    final CallGroup g = tile.group;
    final ValueChanged<CallMark> mark = tile.onMark!;
    final bool off = tile.busy;
    final bool reached = g.noAnswers >= CallItem.maxNoAnswer;
    final Uri? wa = tile.whatsapp ? CallGrouping.whatsappLink(g, tile.words) : null;
    return Wrap(
      spacing: AppSizes.s8,
      runSpacing: AppSizes.s8,
      children: <Widget>[
        AppButton(
          key: ValueKey<String>('call_group_told_${g.key}'),
          label: DoctorsStrings.dayTold.tr(),
          isLoading: off,
          onPressed: off ? null : () => mark(CallMark.told),
        ),
        if (reached)
          AppButton(
            key: ValueKey<String>('call_group_unreached_${g.key}'),
            label: TaskStrings.callCouldNotReach.tr(),
            variant: AppButtonVariant.secondary,
            onPressed: off ? null : () => mark(CallMark.couldNotReach),
          )
        else
          AppButton(
            key: ValueKey<String>('call_group_no_answer_${g.key}'),
            label: g.noAnswers == 0
                ? DeskStrings.deskCallNoAnswer.tr()
                : TaskStrings.callNoAnswerN.tr(args: <String>['${g.noAnswers}']),
            variant: AppButtonVariant.secondary,
            onPressed: off ? null : () => mark(CallMark.noAnswer),
          ),
        AppButton(
          key: ValueKey<String>('call_group_wrong_${g.key}'),
          label: TaskStrings.callWrongNumber.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: off ? null : onWrong,
        ),
        if (wa != null)
          AppButton(
            key: ValueKey<String>('call_group_whatsapp_${g.key}'),
            label: TaskStrings.callWhatsapp.tr(),
            icon: AppIcons.chat,
            variant: AppButtonVariant.ghost,
            // Opens the clinic's own WhatsApp with the text ready; it does not mark the call told.
            onPressed: () => unawaited(launchUrl(wa, mode: LaunchMode.externalApplication)),
          ),
      ],
    );
  }
}
