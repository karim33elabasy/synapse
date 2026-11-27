import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_pressable.dart';
import 'package:synapse/core/widgets/app_temperature_chip.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_codes.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_person.dart';
import 'package:synapse/features/inbox/presentation/widgets/do_not_message_dialog.dart';
import 'package:synapse/features/inbox/presentation/widgets/inbox_labels.dart';
import 'package:synapse/features/patients/presentation/manager/patient_reach_cubit.dart';

/// The route's [PatientReachCubit], or null where the growth part is not set up.
PatientReachCubit? maybePatientReach(BuildContext context) {
  try {
    return BlocProvider.of<PatientReachCubit>(context);
  } on Object {
    return null;
  }
}

void _said(BuildContext context, Failure? f, String done) {
  if (!context.mounted) {
    return;
  }
  AppToast.show(
    context,
    message: f == null ? done : f.messageKey.tr(),
    tone: f == null ? AppTone.success : (f is NeedsInternetFailure ? AppTone.info : AppTone.danger),
  );
}

/// The temperature beside the name on the profile, with its reason on hover (specs/016 T039).
class PatientTemperatureChip extends StatelessWidget {
  const PatientTemperatureChip({super.key});

  @override
  Widget build(BuildContext context) {
    final PatientReachCubit? cubit = maybePatientReach(context);
    if (cubit == null) {
      return const SizedBox.shrink();
    }
    return BlocBuilder<PatientReachCubit, PatientReachState>(
      bloc: cubit,
      builder: (BuildContext context, PatientReachState s) {
        final InboxPerson? p = s.person;
        final AppTemperature? t = InboxLabels.temperature(p?.temperature);
        if (p == null || t == null) {
          return const SizedBox.shrink();
        }
        return AppTemperatureChip(
          t,
          key: const ValueKey<String>('profile_temperature'),
          reason: InboxLabels.temperatureReason(p.temperature, p.engagement),
        );
      },
    );
  }
}

/// "WhatsApp on this number" beside the phone; with [canEdit] it opens a menu to set it by hand:
/// Confirmed, Has no WhatsApp, Not sure (specs/016 T040). Online.
class PatientWhatsappChip extends StatelessWidget {
  const PatientWhatsappChip({required this.canEdit, super.key});

  final bool canEdit;

  static AppTone _tone(WaState s) => switch (s) {
    WaState.confirmed => AppTone.success,
    WaState.none => AppTone.danger,
    WaState.unknown => AppTone.neutral,
  };

  @override
  Widget build(BuildContext context) {
    final PatientReachCubit? cubit = maybePatientReach(context);
    if (cubit == null) {
      return const SizedBox.shrink();
    }
    final AppColors c = context.colors;
    return BlocBuilder<PatientReachCubit, PatientReachState>(
      bloc: cubit,
      builder: (BuildContext context, PatientReachState s) {
        // Without the Inbox's rows on this PC the state is not known here: say nothing unless
        // the member may set it.
        if (s.person == null || (s.person!.identity == null && !canEdit)) {
          return const SizedBox.shrink();
        }
        final WaState now = s.person?.identity?.waState ?? WaState.unknown;
        final Widget chip = AppStatusChip(
          label: InboxLabels.waState(now),
          tone: _tone(now),
          icon: now == WaState.confirmed ? AppIcons.check : AppIcons.chat,
        );
        if (!canEdit) {
          return chip;
        }
        Future<void> set(WaState to) async {
          final Failure? f = await cubit.setWaState(to);
          if (context.mounted) {
            _said(context, f, InboxStrings.whatsappSaved.tr());
          }
        }

        return MenuAnchor(
          style: MenuStyle(
            backgroundColor: WidgetStatePropertyAll<Color>(c.surface),
            surfaceTintColor: const WidgetStatePropertyAll<Color>(AppColors.transparent),
            side: WidgetStatePropertyAll<BorderSide>(BorderSide(color: c.border)),
          ),
          menuChildren: <Widget>[
            for (final WaState w in const <WaState>[
              WaState.confirmed,
              WaState.none,
              WaState.unknown,
            ])
              MenuItemButton(
                key: ValueKey<String>('profile_wa_${w.value}'),
                leadingIcon: Icon(
                  w == now ? AppIcons.check : null,
                  size: AppSizes.iconDesktop,
                  color: c.primary,
                ),
                onPressed: s.busy || w == now ? null : () => unawaited(set(w)),
                child: Text(
                  InboxLabels.waState(w),
                  style: context.type.body.copyWith(color: c.textPrimary),
                ),
              ),
          ],
          builder: (BuildContext context, MenuController menu, Widget? _) => Tooltip(
            message: InboxStrings.whatsappChange.tr(),
            child: AppPressable(
              key: const ValueKey<String>('profile_wa_state'),
              onPressed: s.busy ? null : () => menu.isOpen ? menu.close() : menu.open(),
              radius: AppSizes.rSm,
              semanticLabel: '${InboxStrings.whatsappTitle.tr()}: ${InboxLabels.waState(now)}',
              builder: (BuildContext context, PressState _) => chip,
            ),
          ),
        );
      },
    );
  }
}

/// "Do not message" on the profile, with its description; switching it on asks why (specs/016
/// T040). Online: the switch follows sync once the clinic has it.
class PatientDoNotMessageSection extends StatelessWidget {
  const PatientDoNotMessageSection({required this.canEdit, super.key});

  /// `patients.edit`.
  final bool canEdit;

  @override
  Widget build(BuildContext context) {
    final PatientReachCubit? cubit = maybePatientReach(context);
    if (cubit == null) {
      return const SizedBox.shrink();
    }
    return BlocBuilder<PatientReachCubit, PatientReachState>(
      bloc: cubit,
      builder: (BuildContext context, PatientReachState s) {
        final InboxPerson? p = s.person;
        if (p == null) {
          return const SizedBox.shrink();
        }
        Future<void> change(bool value) async {
          String? reason;
          if (value) {
            reason = await askDoNotMessageReason(context);
            if (reason == null || !context.mounted) {
              return;
            }
          }
          final Failure? f = await cubit.setDoNotMessage(value: value, reason: reason);
          if (context.mounted) {
            _said(
              context,
              f,
              value
                  ? InboxStrings.personDoNotMessageOn.tr()
                  : InboxStrings.personDoNotMessageOff.tr(),
            );
          }
        }

        return Padding(
          padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s16),
          // As wide as the column, like every section next to it (review A item 13).
          child: SizedBox(
            width: double.infinity,
            child: AppCard(
              child: AppCheckbox(
                key: const ValueKey<String>('profile_do_not_message'),
                value: p.doNotMessage,
                label: InboxStrings.personDoNotMessage.tr(),
                description: InboxStrings.personDoNotMessageDesc.tr(),
                onChanged: canEdit && !s.busy ? (bool v) => unawaited(change(v)) : null,
              ),
            ),
          ),
        );
      },
    );
  }
}
