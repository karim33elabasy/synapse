import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/licence/presentation/widgets/licence_write_scope.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/patients/domain/entities/patient_profile.dart';
import 'package:synapse/features/patients/domain/entities/payer.dart';
import 'package:synapse/features/patients/domain/usecases/profile_usecases.dart';
import 'package:synapse/features/patients/presentation/manager/patient_profile_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/profile_extras_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/watch_patient_cubits.dart';
import 'package:synapse/features/patients/presentation/patients_factory.dart';

String payerKindLabel(PayerKind kind) => switch (kind) {
  PayerKind.insurance => PatientsStrings.payerInsurance,
  PayerKind.company => PatientsStrings.payerCompany,
  PayerKind.syndicate => PatientsStrings.payerSyndicate,
  PayerKind.government => PatientsStrings.payerGovernment,
}.tr();

/// Who pays for this patient's care (insurance, company, syndicate, government).
class PatientPayerSection extends StatelessWidget {
  const PatientPayerSection({
    required this.patientId,
    required this.memberNo,
    required this.payerKinds,
    required this.canEdit,
    this.canAddPayer = false,
    super.key,
  });

  final String patientId;
  final String? memberNo;

  /// The kinds this clinic uses (clinic rules); a new payer can only be one of these.
  final List<PayerKind> payerKinds;
  final bool canEdit;

  /// May add a payer to the clinic list (permission `settings.clinic`, as the server requires).
  final bool canAddPayer;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final String lang = context.locale.languageCode;
    return AppSection(
      title: PatientsStrings.payerTitle.tr(),
      icon: AppIcons.wallet,
      child: BlocBuilder<PatientProfileCubit, StreamState<PatientProfile>>(
        builder: (BuildContext context, StreamState<PatientProfile> state) {
          final Payer? payer = state is SuccessStreamState<PatientProfile>
              ? state.data.payer
              : null;
          final bool writable = canEdit && LicenceWriteScope.canWrite(context);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (payer == null)
                Text(
                  PatientsStrings.payerNone.tr(),
                  style: context.type.body.copyWith(color: c.textMuted),
                )
              else ...<Widget>[
                Wrap(
                  spacing: AppSizes.s8,
                  runSpacing: AppSizes.s4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Text(payer.nameFor(lang), style: context.type.bodyStrong),
                    AppStatusChip(label: payerKindLabel(payer.kind), tone: AppTone.info),
                  ],
                ),
                if (memberNo != null) ...<Widget>[
                  const SizedBox(height: AppSizes.s4),
                  Text(
                    '${PatientsStrings.payerMemberNo.tr()}: $memberNo',
                    style: context.type.body.copyWith(color: c.textMuted),
                    textDirection: ui.TextDirection.ltr,
                  ),
                ],
              ],
              if (writable) ...<Widget>[
                const SizedBox(height: AppSizes.s12),
                AppButton(
                  label: (payer == null ? PatientsStrings.payerChoose : PatientsStrings.payerChange)
                      .tr(),
                  variant: AppButtonVariant.soft,
                  icon: payer == null ? AppIcons.add : AppIcons.edit,
                  onPressed: () => showPayerDialog(
                    context,
                    patientId: patientId,
                    current: payer,
                    memberNo: memberNo,
                    payerKinds: payerKinds,
                    canAddPayer: canAddPayer,
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

Future<void> showPayerDialog(
  BuildContext context, {
  required String patientId,
  required Payer? current,
  required String? memberNo,
  required List<PayerKind> payerKinds,
  bool canAddPayer = false,
}) {
  final PatientsFactory factory = context.read<PatientsFactory>();
  return showDialog<void>(
    context: context,
    barrierColor: context.colors.scrim,
    barrierDismissible: false,
    builder: (BuildContext dialogContext) => MultiBlocProvider(
      providers: <BlocProvider<dynamic>>[
        BlocProvider<WatchPayersCubit>(create: (_) => factory.createPayersCubit()..watch()),
        BlocProvider<ProfileExtrasCubit>(create: (_) => factory.createExtrasCubit()),
      ],
      child: _PayerDialog(
        patientId: patientId,
        current: current,
        memberNo: memberNo,
        payerKinds: payerKinds,
        canAddPayer: canAddPayer,
      ),
    ),
  );
}

class _PayerDialog extends StatefulWidget {
  const _PayerDialog({
    required this.patientId,
    required this.current,
    required this.memberNo,
    required this.payerKinds,
    required this.canAddPayer,
  });

  final String patientId;
  final Payer? current;
  final String? memberNo;
  final List<PayerKind> payerKinds;
  final bool canAddPayer;

  @override
  State<_PayerDialog> createState() => _PayerDialogState();
}

class _PayerDialogState extends State<_PayerDialog> {
  late final TextEditingController _memberNo = TextEditingController(text: widget.memberNo ?? '');
  final TextEditingController _newName = TextEditingController();
  Payer? _picked;
  bool _none = false;
  bool _adding = false;
  late PayerKind _newKind = widget.payerKinds.isEmpty
      ? PayerKind.insurance
      : widget.payerKinds.first;
  String? _error;

  @override
  void initState() {
    super.initState();
    _picked = widget.current;
  }

  @override
  void dispose() {
    _memberNo.dispose();
    _newName.dispose();
    super.dispose();
  }

  void _save() {
    final ProfileExtrasCubit cubit = context.read<ProfileExtrasCubit>();
    if (cubit.state is SavingProfileExtrasState || !LicenceWriteScope.canWriteNow(context)) {
      return;
    }
    setState(() => _error = null);
    if (_adding && widget.canAddPayer) {
      cubit.addAndSetPayer(
        contactId: widget.patientId,
        payer: SavePayerParams(kind: _newKind, name: _newName.text),
        memberNo: _memberNo.text,
      );
      return;
    }
    cubit.setPayer(
      SetPayerParams(
        contactId: widget.patientId,
        payerId: _none ? null : _picked?.id,
        memberNo: _memberNo.text,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final String lang = context.locale.languageCode;
    return BlocConsumer<ProfileExtrasCubit, ProfileExtrasState>(
      listener: (BuildContext context, ProfileExtrasState state) {
        if (state is DoneProfileExtrasState) {
          AppToast.show(context, message: PatientsStrings.payerSaved.tr());
          Navigator.of(context).pop();
        } else if (state is FailureProfileExtrasState) {
          setState(() => _error = state.failure.messageKey.tr());
        }
      },
      builder: (BuildContext context, ProfileExtrasState state) {
        final bool saving = state is SavingProfileExtrasState;
        final AppColors c = context.colors;
        return PopScope(
          canPop: !saving,
          child: AppDialog(
            title: PatientsStrings.payerTitle.tr(),
            body: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (_adding) ...<Widget>[
                  AppSelect<PayerKind>(
                    label: PatientsStrings.payerKindLabel.tr(),
                    placeholder: PatientsStrings.payerKindLabel.tr(),
                    items: widget.payerKinds.isEmpty ? PayerKind.values : widget.payerKinds,
                    labelOf: payerKindLabel,
                    value: _newKind,
                    onChanged: (PayerKind k) => setState(() => _newKind = k),
                  ),
                  const SizedBox(height: AppSizes.s12),
                  AppTextField(
                    controller: _newName,
                    label: PatientsStrings.payersName.tr(),
                    maxLength: 80,
                    autofocus: true,
                  ),
                  const SizedBox(height: AppSizes.s4),
                  AppButton(
                    label: CommonStrings.back.tr(),
                    variant: AppButtonVariant.ghost,
                    icon: AppIcons.back(context),
                    onPressed: saving ? null : () => setState(() => _adding = false),
                  ),
                ] else
                  BlocBuilder<WatchPayersCubit, StreamState<List<Payer>>>(
                    builder: (BuildContext context, StreamState<List<Payer>> s) {
                      final List<Payer> all = s is SuccessStreamState<List<Payer>>
                          ? s.data
                          : const <Payer>[];
                      final List<Payer> items = <Payer>[
                        for (final Payer p in all)
                          if (widget.payerKinds.isEmpty || widget.payerKinds.contains(p.kind)) p,
                      ];
                      final Payer? shown = _none
                          ? null
                          : items.where((Payer p) => p.id == _picked?.id).firstOrNull ?? _picked;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          AppSelect<Payer>(
                            label: PatientsStrings.payerChoose.tr(),
                            placeholder: PatientsStrings.payerChoose.tr(),
                            items: items,
                            labelOf: (Payer p) => '${p.nameFor(lang)} · ${payerKindLabel(p.kind)}',
                            value: shown,
                            onChanged: (Payer p) => setState(() {
                              _picked = p;
                              _none = false;
                            }),
                            addNewLabel: widget.canAddPayer
                                ? PatientsStrings.payerAddNew.tr()
                                : null,
                            onAddNew: widget.canAddPayer
                                ? () => setState(() {
                                    _adding = true;
                                    _none = false;
                                  })
                                : null,
                          ),
                          if (widget.current != null || _picked != null) ...<Widget>[
                            const SizedBox(height: AppSizes.s4),
                            AppButton(
                              label: PatientsStrings.payerRemove.tr(),
                              variant: AppButtonVariant.ghost,
                              onPressed: _none ? null : () => setState(() => _none = true),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                if (!_none) ...<Widget>[
                  const SizedBox(height: AppSizes.s12),
                  AppTextField(
                    controller: _memberNo,
                    label: PatientsStrings.payerMemberNo.tr(),
                    maxLength: SetPayerUsecase.maxMemberNo,
                    ltr: true,
                  ),
                ],
                if (_error != null) ...<Widget>[
                  const SizedBox(height: AppSizes.s12),
                  Text(_error!, style: context.type.body.copyWith(color: c.danger)),
                ],
              ],
            ),
            actions: <Widget>[
              AppButton(
                label: CommonStrings.cancel.tr(),
                variant: AppButtonVariant.ghost,
                onPressed: saving ? null : () => Navigator.of(context).pop(),
              ),
              AppButton(
                label: CommonStrings.save.tr(),
                isLoading: saving,
                onPressed: saving || (!_adding && !_none && _picked == null) ? null : _save,
              ),
            ],
          ),
        );
      },
    );
  }
}
