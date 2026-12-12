import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/manager/draft_registry.dart';
import 'package:synapse/core/db/cols/contacts_cols.dart';
import 'package:synapse/core/licence/presentation/widgets/licence_write_scope.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/core/widgets/app_value_text.dart';
import 'package:synapse/core/widgets/draft_scope.dart';
import 'package:synapse/features/patients/domain/entities/merge_preview.dart';
import 'package:synapse/features/patients/domain/entities/merge_request.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/patients/domain/rules/merge_rule.dart';
import 'package:synapse/features/patients/domain/usecases/merge_usecases.dart';
import 'package:synapse/features/patients/presentation/manager/merge_cubits.dart';
import 'package:synapse/features/patients/presentation/manager/watch_patients_cubit.dart';
import 'package:synapse/features/patients/presentation/patients_factory.dart';

/// Opens the three-step merge: pick the other record, compare, confirm.
/// Resolves to the kept (survivor) patient's id when the merge went through.
Future<String?> showMergePatientsSheet(
  BuildContext context, {
  required PatientsFactory factory,
  required String patientId,
  PatientSummaryEntity? other,
}) {
  return showAppSideSheet<String>(
    context,
    builder: (_) => MultiBlocProvider(
      providers: <BlocProvider<dynamic>>[
        BlocProvider<MergeCubit>(create: (_) => factory.createMergeCubit()),
        BlocProvider<MergePreviewCubit>(create: (_) => factory.createMergePreviewCubit()),
        BlocProvider<WatchPatientsCubit>(create: (_) => factory.createSearchCubit()..watch()),
      ],
      child: MergePatientsSheet(patientId: patientId, other: other),
    ),
  );
}

class MergePatientsSheet extends StatefulWidget {
  const MergePatientsSheet({required this.patientId, this.other, super.key});

  final String patientId;

  /// The other record when it is already known (a possible duplicate, "same person"): the sheet opens on the
  /// comparison step.
  final PatientSummaryEntity? other;

  @override
  State<MergePatientsSheet> createState() => _MergePatientsSheetState();
}

class _MergePatientsSheetState extends State<MergePatientsSheet> {
  final TextEditingController _search = TextEditingController();
  final TextEditingController _reason = TextEditingController();
  final TextEditingController _confirm = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  int _step = 0;
  PatientSummaryEntity? _other;
  final Map<String, MergeSide> _choices = <String, MergeSide>{};

  late final DraftHandle _draft = DraftHandle(
    hasContent: () => _other != null || _reason.text.isNotEmpty,
    discard: () {
      if (mounted) {
        Navigator.of(context).pop();
      }
    },
  );
  DraftRegistry? _drafts;

  @override
  void initState() {
    super.initState();
    final PatientSummaryEntity? other = widget.other;
    if (other != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _pick(other);
        }
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _drafts ??= DraftScope.maybeOf(context)?..add(_draft);
  }

  @override
  void dispose() {
    _drafts?.remove(_draft);
    _search.dispose();
    _reason.dispose();
    _confirm.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  bool get _confirmed =>
      _reasonOk &&
      _confirm.text.trim().toLowerCase() ==
          PatientsStrings.mergeConfirmWord.tr().trim().toLowerCase();

  /// The reason is required (review A item 15).
  bool get _reasonOk => _reason.text.trim().length >= MergePatientsUsecase.minReasonLength;

  Future<void> _close() async {
    // Never leave mid-save: the write would finish with nobody to report it.
    if (context.read<MergeCubit>().state is SavingMergeState) {
      return;
    }
    if (_other != null || _reason.text.isNotEmpty) {
      final bool discard = await showAppConfirm(
        context,
        title: PatientsStrings.discardTitle.tr(),
        body: PatientsStrings.discardBody.tr(),
        confirmLabel: PatientsStrings.discardConfirm.tr(),
        cancelLabel: PatientsStrings.discardKeep.tr(),
        danger: true,
      );
      if (discard != true || !mounted) {
        return;
      }
    }
    Navigator.of(context).pop();
  }

  void _pick(PatientSummaryEntity p) {
    setState(() {
      _other = p;
      _choices.clear();
      _step = 1;
    });
    context.read<MergePreviewCubit>().load(a: widget.patientId, b: p.id);
  }

  void _back() {
    if (_step == 1) {
      context.read<MergePreviewCubit>().reset();
      setState(() {
        _other = null;
        _step = 0;
      });
    } else if (_step == 2) {
      setState(() {
        _confirm.clear();
        _step = 1;
      });
    }
  }

  void _submit() {
    final PatientSummaryEntity? other = _other;
    final MergePreviewState ps = context.read<MergePreviewCubit>().state;
    if (other == null ||
        !_confirmed ||
        ps is! LoadedMergePreviewState ||
        !ps.preview.canMerge ||
        context.read<MergeCubit>().state is SavingMergeState ||
        !LicenceWriteScope.canWriteNow(context)) {
      return;
    }
    context.read<MergeCubit>().merge(
      a: widget.patientId,
      b: other.id,
      choices: Map<String, MergeSide>.of(_choices),
      reason: _reason.text,
      deviceTs: context.read<ClockService>().now(),
    );
  }

  void _onState(BuildContext context, MergeState state) {
    if (state is DoneMergeState) {
      AppToast.show(context, message: PatientsStrings.mergeDone.tr(), tone: AppTone.success);
      final MergePreviewState ps = context.read<MergePreviewCubit>().state;
      Navigator.of(context).pop(ps is LoadedMergePreviewState ? ps.preview.survivor.id : null);
    } else if (state is FailureMergeState) {
      AppToast.show(context, message: state.failure.messageKey.tr(), tone: AppTone.danger);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<MergeCubit, MergeState>(
      listener: _onState,
      builder: (BuildContext context, MergeState mergeState) {
        final bool saving = mergeState is SavingMergeState;
        final MergePreviewState ps = context.watch<MergePreviewCubit>().state;
        final bool canGo = ps is LoadedMergePreviewState && ps.preview.canMerge;
        return CallbackShortcuts(
          bindings: <ShortcutActivator, VoidCallback>{
            const SingleActivator(LogicalKeyboardKey.enter, control: true): _submit,
          },
          child: AppSideSheet(
            title: PatientsStrings.mergeTitle.tr(),
            closeTooltip: PatientsStrings.close.tr(),
            onCloseRequested: _close,
            footer: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: <Widget>[
                if (_step > 0 && !saving) ...<Widget>[
                  AppButton(
                    key: const ValueKey<String>('merge_back'),
                    label: PatientsStrings.mergeBack.tr(),
                    variant: AppButtonVariant.ghost,
                    onPressed: _back,
                  ),
                  const SizedBox(width: AppSizes.s8),
                ],
                AppButton(
                  key: const ValueKey<String>('merge_cancel'),
                  label: PatientsStrings.cancel.tr(),
                  variant: AppButtonVariant.ghost,
                  onPressed: saving ? null : _close,
                ),
                if (LicenceWriteScope.canWrite(context)) ...<Widget>[
                  if (_step == 1) ...<Widget>[
                    const SizedBox(width: AppSizes.s8),
                    AppButton(
                      key: const ValueKey<String>('merge_next'),
                      label: PatientsStrings.mergeNext.tr(),
                      onPressed: canGo ? () => setState(() => _step = 2) : null,
                    ),
                  ],
                  if (_step == 2) ...<Widget>[
                    const SizedBox(width: AppSizes.s8),
                    AppButton(
                      key: const ValueKey<String>('merge_confirm'),
                      label: PatientsStrings.mergeConfirmAction.tr(),
                      variant: AppButtonVariant.danger,
                      isLoading: saving,
                      onPressed: _confirmed && !saving ? _submit : null,
                    ),
                  ],
                ],
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _Steps(step: _step),
                const SizedBox(height: AppSizes.s16),
                if (_step == 0) _pickStep(context),
                if (_step == 1) _compareStep(context, ps),
                if (_step == 2 && ps is LoadedMergePreviewState) _confirmStep(context, ps.preview),
              ],
            ),
          ),
        );
      },
    );
  }

  //==========================================================================
  // STEP 1: PICK
  //==========================================================================

  Widget _pickStep(BuildContext context) {
    final AppColors c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(PatientsStrings.mergePick.tr(), style: context.type.body),
        const SizedBox(height: AppSizes.s12),
        AppTextField(
          key: const ValueKey<String>('merge_search'),
          controller: _search,
          focusNode: _searchFocus,
          autofocus: true,
          label: PatientsStrings.familySearchLabel.tr(),
          hint: PatientsStrings.familySearchHint.tr(),
          prefixIcon: AppIcons.search,
          onChanged: (String v) => context.read<WatchPatientsCubit>().search(v),
        ),
        const SizedBox(height: AppSizes.s12),
        BlocBuilder<WatchPatientsCubit, WatchPatientsState>(
          builder: (BuildContext context, WatchPatientsState state) {
            if (state is FailureWatchPatientsState) {
              return Text(
                state.failure.messageKey.tr(),
                style: context.type.body.copyWith(color: c.danger),
              );
            }
            if (state is! SuccessWatchPatientsState) {
              return const Padding(
                padding: EdgeInsetsDirectional.all(AppSizes.s16),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final List<PatientSummaryEntity> rows = state.patients
                .where((PatientSummaryEntity p) => p.id != widget.patientId)
                .toList();
            if (rows.isEmpty) {
              return Text(
                PatientsStrings.familyNoResults.tr(),
                style: context.type.body.copyWith(color: c.textSecondary),
              );
            }
            return Column(
              children: <Widget>[
                for (final PatientSummaryEntity p in rows)
                  AppListTile(
                    key: ValueKey<String>('merge_pick_${p.id}'),
                    title: p.fullName,
                    subtitle: AppPhoneText(p.phone),
                    onPressed: () => _pick(p),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  //==========================================================================
  // STEP 2: COMPARE
  //==========================================================================

  String _fieldLabel(String name) => switch (name) {
    ContactsCols.fullName => PatientsStrings.mergeFieldName,
    ContactsCols.phoneE164 => PatientsStrings.mergeFieldPhone,
    ContactsCols.phone2 => PatientsStrings.fieldPhone2,
    ContactsCols.gender => PatientsStrings.fieldGender,
    ContactsCols.birthDate => PatientsStrings.fieldBirthDate,
    ContactsCols.area => PatientsStrings.fieldArea,
    ContactsCols.nationalId => PatientsStrings.nationalId,
    ContactsCols.email => PatientsStrings.mergeFieldEmail,
    _ => PatientsStrings.fieldNotes,
  }.tr();

  String _value(String? v) => v == null || v.isEmpty ? PatientsStrings.mergeValueEmpty.tr() : v;

  Widget _compareStep(BuildContext context, MergePreviewState ps) {
    final AppColors c = context.colors;
    if (ps is FailureMergePreviewState) {
      return Text(ps.failure.messageKey.tr(), style: context.type.body.copyWith(color: c.danger));
    }
    if (ps is! LoadedMergePreviewState) {
      return const Padding(
        padding: EdgeInsetsDirectional.all(AppSizes.s16),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    final MergePreview pv = ps.preview;
    final List<MergeField> differing = pv.fields
        .where((MergeField f) => f.survivor != f.merged)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          PatientsStrings.mergeKeptRecord.tr(args: <String>[pv.survivor.fullName]),
          style: context.type.label,
        ),
        const SizedBox(height: AppSizes.s4),
        Text(
          PatientsStrings.mergeFoldedRecord.tr(args: <String>[pv.merged.fullName]),
          style: context.type.body.copyWith(color: c.textSecondary),
        ),
        const SizedBox(height: AppSizes.s16),
        for (final MergeBlocker b in pv.blockers)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s8),
            child: Text(
              switch (b.kind) {
                MergeBlockerKind.sameRecord => PatientsStrings.mergeSame,
                MergeBlockerKind.alreadyMerged => PatientsStrings.mergeAlreadyMerged,
                MergeBlockerKind.openTicket => PatientsStrings.mergeTicketOpen,
              }.tr(),
              style: context.type.body.copyWith(color: c.danger),
            ),
          ),
        Text(PatientsStrings.mergeCompare.tr(), style: context.type.title),
        const SizedBox(height: AppSizes.s8),
        if (differing.isEmpty)
          Text(
            PatientsStrings.mergeNoDifferences.tr(),
            style: context.type.body.copyWith(color: c.textSecondary),
          )
        else
          for (final MergeField f in differing) _fieldRow(context, f, pv),
        const SizedBox(height: AppSizes.s16),
        Text(PatientsStrings.mergeMovesTitle.tr(), style: context.type.title),
        const SizedBox(height: AppSizes.s8),
        _countRow(context, PatientsStrings.mergeVisits, pv.mergedCounts.visits),
        _countRow(context, PatientsStrings.mergeInvoices, pv.mergedCounts.invoices),
        _countRow(context, PatientsStrings.mergePayments, pv.mergedCounts.payments),
        _countRow(context, PatientsStrings.mergeAppointments, pv.mergedCounts.appointments),
      ],
    );
  }

  Widget _fieldRow(BuildContext context, MergeField f, MergePreview pv) {
    final MergeSide side = _choices[f.name] ?? MergeSide.survivor;
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(_fieldLabel(f.name), style: context.type.label),
          const SizedBox(height: AppSizes.s4),
          Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            children: <Widget>[
              AppChip(
                key: ValueKey<String>('merge_keep_${f.name}'),
                label: _value(f.survivor),
                selected: side == MergeSide.survivor,
                onPressed: () => setState(() => _choices[f.name] = MergeSide.survivor),
              ),
              AppChip(
                key: ValueKey<String>('merge_use_${f.name}'),
                label: _value(f.merged),
                selected: side == MergeSide.merged,
                onPressed: () => setState(() => _choices[f.name] = MergeSide.merged),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _countRow(BuildContext context, String label, int n) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s4),
      child: Row(
        children: <Widget>[
          Expanded(child: Text(label.tr(), style: context.type.body)),
          Text(n.toString(), style: context.type.label),
        ],
      ),
    );
  }

  //==========================================================================
  // STEP 3: CONFIRM
  //==========================================================================

  Widget _confirmStep(BuildContext context, MergePreview pv) {
    final AppColors c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(PatientsStrings.mergeWarning.tr(), style: context.type.body.copyWith(color: c.danger)),
        const SizedBox(height: AppSizes.s16),
        AppTextField(
          key: const ValueKey<String>('merge_reason'),
          controller: _reason,
          label: PatientsStrings.mergeReasonLabel.tr(),
          hint: PatientsStrings.mergeReasonHint.tr(),
          kind: AppTextFieldKind.multiline,
          errorText: _reasonOk || _reason.text.isEmpty
              ? null
              : PatientsStrings.mergeReasonNeeded.tr(),
          description: _reason.text.isEmpty ? PatientsStrings.mergeReasonNeeded.tr() : null,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: AppSizes.s16),
        AppTextField(
          key: const ValueKey<String>('merge_confirm_text'),
          controller: _confirm,
          autofocus: true,
          label: PatientsStrings.mergeConfirmHint.tr(
            args: <String>[PatientsStrings.mergeConfirmWord.tr()],
          ),
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _submit(),
        ),
      ],
    );
  }
}

class _Steps extends StatelessWidget {
  const _Steps({required this.step});

  final int step;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final List<String> labels = <String>[
      PatientsStrings.mergeStep1,
      PatientsStrings.mergeStep2,
      PatientsStrings.mergeStep3,
    ];
    return Row(
      children: <Widget>[
        for (int i = 0; i < labels.length; i++)
          Expanded(
            child: Text(
              labels[i].tr(),
              style: context.type.label.copyWith(
                color: i == step ? c.textPrimary : c.textSecondary,
              ),
            ),
          ),
      ],
    );
  }
}
