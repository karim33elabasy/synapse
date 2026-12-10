import 'dart:async';

import 'package:dartz/dartz.dart' show Either, Right;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/core/widgets/app_value_text.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/patients/domain/params/journey_params.dart';
import 'package:synapse/features/patients/presentation/manager/link_lead_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/watch_patients_cubit.dart';
import 'package:synapse/features/patients/presentation/patients_factory.dart';
import 'package:synapse/features/patients/presentation/widgets/register_patient_sheet.dart';

/// Tells how a link went: "Linked to (name)", or "Will link when online".
void showLinkOutcome(BuildContext context, Either<Failure, LinkOutcome> r, String patientName) {
  if (!context.mounted) {
    return;
  }
  r.fold(
    (Failure f) => AppToast.show(context, message: f.messageKey.tr(), tone: AppTone.danger),
    (LinkOutcome o) => AppToast.show(
      context,
      message: o == LinkOutcome.linked
          ? InboxStrings.personLinked.tr(args: <String>[patientName])
          : InboxStrings.personLinkWaiting.tr(),
      tone: o == LinkOutcome.linked ? AppTone.success : AppTone.info,
    ),
  );
}

/// **Register as patient** from a lead (the Inbox's person pane): the register sheet, prefilled,
/// links the lead on save. "Same person" on a phone match links the lead to that patient instead.
Future<void> registerLeadAsPatient(
  BuildContext context, {
  required PatientsFactory factory,
  required String leadId,
  required String name,
  required String phone,
}) async {
  final RegisterSheetResult? r = await showRegisterPatientSheet(
    context,
    factory: factory,
    initialName: name,
    initialPhone: phone,
    leadId: leadId,
  );
  if (r == null || !context.mounted) {
    return;
  }
  if (r.patient != null) {
    final LinkLeadCubit Function()? make = factory.createLinkLeadCubit;
    // The link went with the registration; say whether it has reached the clinic yet.
    final bool online = make == null || await _online(make);
    if (context.mounted) {
      showLinkOutcome(
        context,
        Right<Failure, LinkOutcome>(online ? LinkOutcome.linked : LinkOutcome.waiting),
        r.patient!.fullName,
      );
    }
    return;
  }
  final String? existing = r.existingPatientId;
  final LinkLeadCubit Function()? make = factory.createLinkLeadCubit;
  if (existing == null || make == null) {
    return;
  }
  final LinkLeadCubit cubit = make();
  final Either<Failure, LinkOutcome> out = await cubit.link(
    LinkLeadParams(leadId: leadId, patientId: existing),
  );
  await cubit.close();
  if (context.mounted) {
    showLinkOutcome(context, out, name);
  }
}

Future<bool> _online(LinkLeadCubit Function() make) async {
  final LinkLeadCubit c = make();
  final bool online = await c.isOnline();
  await c.close();
  return online;
}

/// "Same person?" in the Inbox: joins two conversations that look like one person (QA round F10) with the same
/// person-link flow. [fromId] (a lead) is folded into [intoId] (a patient, or the other lead). Asks first, works
/// offline (the link waits in the upload queue).
Future<void> linkSamePerson(
  BuildContext context, {
  required PatientsFactory factory,
  required String fromId,
  required String intoId,
  required String intoName,
}) async {
  final LinkLeadCubit Function()? make = factory.createLinkLeadCubit;
  if (make == null) {
    return;
  }
  final bool ok = await showAppConfirm(
    context,
    title: InboxStrings.personSameConfirm.tr(args: <String>[intoName]),
    body: InboxStrings.personSameConfirmBody.tr(),
    confirmLabel: InboxStrings.personLinkAction.tr(),
    cancelLabel: CommonStrings.cancel.tr(),
  );
  if (!ok || !context.mounted) {
    return;
  }
  final LinkLeadCubit cubit = make();
  final Either<Failure, LinkOutcome> r = await cubit.link(
    LinkLeadParams(leadId: fromId, patientId: intoId),
  );
  await cubit.close();
  if (context.mounted) {
    showLinkOutcome(context, r, intoName);
  }
}

/// **Link to an existing patient** (specs/016 Person pane): search, pick, confirm. Works offline.
Future<void> showLinkLeadDialog(
  BuildContext context, {
  required PatientsFactory factory,
  required String leadId,
}) async {
  final LinkLeadCubit Function()? make = factory.createLinkLeadCubit;
  if (make == null) {
    return;
  }
  final PatientSummaryEntity? picked = await showAppDialog<PatientSummaryEntity>(
    context,
    builder: (_) => BlocProvider<WatchPatientsCubit>(
      create: (_) => factory.createSearchCubit()..watch(),
      child: _PickPatientDialog(leadId: leadId),
    ),
  );
  if (picked == null || !context.mounted) {
    return;
  }
  final bool ok = await showAppConfirm(
    context,
    title: InboxStrings.personLinkConfirm.tr(args: <String>[picked.fullName]),
    body: InboxStrings.personLinkConfirmBody.tr(),
    confirmLabel: InboxStrings.personLinkAction.tr(),
    cancelLabel: CommonStrings.cancel.tr(),
  );
  if (!ok || !context.mounted) {
    return;
  }
  final LinkLeadCubit cubit = make();
  final Either<Failure, LinkOutcome> r = await cubit.link(
    LinkLeadParams(leadId: leadId, patientId: picked.id),
  );
  await cubit.close();
  if (context.mounted) {
    showLinkOutcome(context, r, picked.fullName);
  }
}

class _PickPatientDialog extends StatefulWidget {
  const _PickPatientDialog({required this.leadId});

  final String leadId;

  @override
  State<_PickPatientDialog> createState() => _PickPatientDialogState();
}

class _PickPatientDialogState extends State<_PickPatientDialog> {
  final TextEditingController _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    return AppDialog(
      title: InboxStrings.personLink.tr(),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s12,
        children: <Widget>[
          AppTextField(
            key: const ValueKey<String>('link_search'),
            controller: _search,
            autofocus: true,
            kind: AppTextFieldKind.search,
            placeholder: InboxStrings.personLinkSearch.tr(),
            help: InboxStrings.personLinkSearchHelp.tr(),
            onChanged: (String v) => context.read<WatchPatientsCubit>().search(v),
          ),
          BlocBuilder<WatchPatientsCubit, WatchPatientsState>(
            builder: (BuildContext context, WatchPatientsState s) {
              if (s is FailureWatchPatientsState) {
                return Text(s.failure.messageKey.tr(), style: t.body.copyWith(color: c.danger));
              }
              if (s is! SuccessWatchPatientsState) {
                return const AppSkeleton(rows: 3);
              }
              final List<PatientSummaryEntity> rows = <PatientSummaryEntity>[
                for (final PatientSummaryEntity p in s.patients)
                  if (p.id != widget.leadId) p,
              ];
              if (rows.isEmpty) {
                return Text(
                  PatientsStrings.searchNoResults.tr(),
                  style: t.body.copyWith(color: c.textSecondary),
                );
              }
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  for (final PatientSummaryEntity p in rows)
                    AppListTile(
                      key: ValueKey<String>('link_pick_${p.id}'),
                      leading: AppAvatar(name: p.fullName),
                      title: p.fullName,
                      subtitle: AppPhoneText(
                        p.phone,
                        style: t.caption.copyWith(color: c.textMuted),
                      ),
                      onPressed: () => Navigator.of(context).pop(p),
                    ),
                ],
              );
            },
          ),
        ],
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
