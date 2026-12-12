import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/strings/tag_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_row.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_temperature_chip.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/core/widgets/app_value_text.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_codes.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_person.dart';
import 'package:synapse/features/inbox/presentation/manager/person_cubit.dart';
import 'package:synapse/features/inbox/presentation/widgets/do_not_message_dialog.dart';
import 'package:synapse/features/inbox/presentation/widgets/inbox_labels.dart';
import 'package:synapse/features/patients/presentation/widgets/came_from_section.dart';
import 'package:synapse/features/patients/presentation/widgets/person_card.dart';
import 'package:synapse/features/tags/domain/entities/tag.dart';
import 'package:synapse/features/tags/presentation/widgets/person_tag_chips.dart';
import 'package:synapse/features/tags/presentation/widgets/tag_pickers.dart';

/// Opens the tag picker for the person of [cubit] (Ctrl+T, or "+ Tag"); a temporary tag asks for
/// its days.
Future<void> showPersonTagPicker(BuildContext context, PersonCubit cubit) async {
  final PickedTag? picked = await pickPersonTag(
    context,
    catalogue: cubit.state.choices,
    has: <String>{
      for (final PersonTagEntity t in cubit.state.person?.tags ?? const <PersonTagEntity>[])
        t.tagId,
    },
  );
  if (picked == null) {
    return;
  }
  final Failure? f = await cubit.addTag(picked.option.id, days: picked.days);
  if (context.mounted) {
    AppToast.show(
      context,
      message: f == null
          ? TagStrings.pickerAdded.tr(args: <String>[picked.option.label])
          : f.messageKey.tr(),
      tone: f == null ? AppTone.success : AppTone.danger,
    );
  }
}

/// The person pane (specs/016 "Person pane"): who writes, how warm, their tags, their journeys,
/// where they came from, last visit and next appointment, **Book**, **Open profile** and "Do not
/// message". A lead also gets **Register as patient** and **Link to an existing patient**; the
/// link is queued like any other change, so the pane says "Will link when online" until it lands.
class PersonPane extends StatelessWidget {
  const PersonPane({
    required this.canTag,
    required this.canEdit,
    this.onBook,
    this.onOpenProfile,
    this.onRegister,
    this.onLink,
    this.journeys,
    this.rating,
    super.key,
  });

  final bool canTag;

  /// May change "Do not message" (`patients.edit`).
  final bool canEdit;
  final ValueChanged<InboxPerson>? onBook;
  final ValueChanged<String>? onOpenProfile;

  /// **Register as patient** for a lead (the register sheet, prefilled); null without
  /// `patients.create`.
  final ValueChanged<InboxPerson>? onRegister;

  /// **Link to an existing patient** for a lead; null without `patients.edit`.
  final ValueChanged<InboxPerson>? onLink;

  /// The person's journeys (from the patients part); null hides them.
  final Widget Function(String contactId)? journeys;

  /// The open conversation's rating card (specs/017 T049); null hides it.
  final Widget? rating;

  Future<void> _doNotMessage(BuildContext context, PersonCubit cubit, bool value) async {
    String? reason;
    if (value) {
      reason = await askDoNotMessageReason(context);
      if (reason == null || !context.mounted) {
        return;
      }
    }
    final Failure? f = await cubit.setDoNotMessage(value: value, reason: reason);
    if (!context.mounted) {
      return;
    }
    final bool offline = f is NeedsInternetFailure;
    AppToast.show(
      context,
      message: f == null
          ? (value
                ? InboxStrings.personDoNotMessageOn.tr()
                : InboxStrings.personDoNotMessageOff.tr())
          : f.messageKey.tr(),
      tone: f == null ? AppTone.success : (offline ? AppTone.info : AppTone.danger),
    );
  }

  @override
  Widget build(BuildContext context) {
    final PersonCubit cubit = context.read<PersonCubit>();
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final String lang = Localizations.localeOf(context).languageCode;
    return BlocBuilder<PersonCubit, PersonState>(
      builder: (BuildContext context, PersonState s) {
        final InboxPerson? p = s.person;
        if (!s.loaded) {
          return const AppSkeleton(rows: 4);
        }
        if (p == null) {
          return const SizedBox.shrink();
        }
        final AppTemperature? temp = InboxLabels.temperature(p.temperature);
        return SingleChildScrollView(
          padding: const EdgeInsets.all(AppSizes.s16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.s16,
            children: <Widget>[
              Row(
                spacing: AppSizes.s12,
                children: <Widget>[
                  AppAvatar(name: p.name, size: AppSizes.s40),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(p.name, style: t.subtitle.copyWith(color: c.textPrimary)),
                        AppPhoneText(p.phone, style: t.caption.copyWith(color: c.textMuted)),
                      ],
                    ),
                  ),
                ],
              ),
              // Core's person card (specs/031 7): stage, next step and quick actions of a registered person.
              if (!p.isLead) PersonCard(contactId: p.contactId, compact: true, canEdit: canEdit),
              Wrap(
                spacing: AppSizes.s8,
                runSpacing: AppSizes.s8,
                children: <Widget>[
                  if (p.isLead)
                    AppStatusChip(label: InboxStrings.personNewLead.tr(), tone: AppTone.primary),
                  if (temp != null) AppTemperatureChip(temp, reason: _reason(p)),
                ],
              ),
              Text(_reason(p), style: t.caption.copyWith(color: c.textSecondary)),
              ?rating,
              if (p.isLead && p.linkWaiting)
                AppStatusChip(
                  key: const ValueKey<String>('inbox_link_waiting'),
                  label: InboxStrings.personLinkWaiting.tr(),
                  icon: AppIcons.syncWaiting,
                )
              else if (p.isLead && (onRegister != null || onLink != null))
                Wrap(
                  spacing: AppSizes.s8,
                  runSpacing: AppSizes.s8,
                  children: <Widget>[
                    if (onRegister != null)
                      AppButton(
                        key: const ValueKey<String>('inbox_register'),
                        label: InboxStrings.personRegister.tr(),
                        icon: AppIcons.add,
                        onPressed: () => onRegister!(p),
                      ),
                    if (onLink != null)
                      AppButton(
                        key: const ValueKey<String>('inbox_link'),
                        label: InboxStrings.personLink.tr(),
                        variant: AppButtonVariant.secondary,
                        onPressed: () => onLink!(p),
                      ),
                  ],
                ),
              _Section(
                title: TagStrings.title.tr(),
                child: PersonTagChips(
                  tags: p.tags,
                  addKey: const ValueKey<String>('inbox_add_tag'),
                  addLabel: InboxStrings.termsTag.tr(),
                  onAdd: canTag ? () => unawaited(showPersonTagPicker(context, cubit)) : null,
                  onRemove: canTag
                      ? (PersonTagEntity tag) => unawaited(cubit.removeTag(tag.tagId))
                      : null,
                ),
              ),
              if (journeys != null) journeys!(p.contactId),
              AppInfoRow(
                label: InboxStrings.whatsappTitle.tr(),
                value: InboxLabels.waState(p.identity?.waState ?? WaState.unknown),
              ),
              AppInfoRow(
                label: InboxStrings.termsEngagement.tr(),
                value: InboxLabels.engagement(p.engagement),
              ),
              AppInfoRow(
                label: InboxStrings.personCameFrom.tr(),
                value: p.firstTouch?.fromForm ?? false
                    ? cameFromFormLabel(p.firstTouch!.formPage, p.firstTouch!.formCampaign)
                    : p.firstTouch?.fromAd ?? false
                    ? InboxStrings.personCameAd.tr(
                        args: <String>[
                          p.firstTouch?.headline ?? '',
                          AppFormat.date(p.firstTouch!.touchedAt.toLocal(), lang),
                        ],
                      )
                    : InboxStrings.personCameDirect.tr(),
              ),
              if (!p.isLead) ...<Widget>[
                AppInfoRow(
                  label: InboxStrings.personLastVisit.tr(),
                  value: _day(p.lastVisit, lang) ?? InboxStrings.personNoVisits.tr(),
                ),
                AppInfoRow(
                  label: InboxStrings.personNextAppointment.tr(),
                  value: _day(p.nextAppointment, lang) ?? InboxStrings.personNoAppointment.tr(),
                ),
              ],
              Wrap(
                spacing: AppSizes.s8,
                runSpacing: AppSizes.s8,
                children: <Widget>[
                  if (onBook != null)
                    AppButton(
                      key: const ValueKey<String>('inbox_book'),
                      label: InboxStrings.personBook.tr(),
                      shortcutHint: 'F3',
                      onPressed: () => onBook!(p),
                    ),
                  if (onOpenProfile != null)
                    AppButton(
                      key: const ValueKey<String>('inbox_open_profile'),
                      label: InboxStrings.personOpenProfile.tr(),
                      variant: AppButtonVariant.secondary,
                      onPressed: () => onOpenProfile!(p.contactId),
                    ),
                ],
              ),
              AppCheckbox(
                key: const ValueKey<String>('inbox_do_not_message'),
                value: p.doNotMessage,
                label: InboxStrings.personDoNotMessage.tr(),
                description: InboxStrings.personDoNotMessageDesc.tr(),
                onChanged: canEdit && !s.busy
                    ? (bool v) => unawaited(_doNotMessage(context, cubit, v))
                    : null,
              ),
            ],
          ),
        );
      },
    );
  }

  static String? _day(String? ymd, String lang) {
    final DateTime? d = ymd == null ? null : DateTime.tryParse(ymd);
    return d == null ? null : AppFormat.date(d, lang);
  }

  /// The temperature's reason in one line.
  static String _reason(InboxPerson p) =>
      InboxLabels.temperatureReason(p.temperature, p.engagement) ??
      InboxLabels.engagementHint(p.engagement);
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSizes.s8,
      children: <Widget>[
        Text(title, style: context.type.label.copyWith(color: context.colors.textSecondary)),
        child,
      ],
    );
  }
}
