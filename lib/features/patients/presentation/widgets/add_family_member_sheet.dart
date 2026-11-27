import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/manager/draft_registry.dart';
import 'package:synapse/core/failure/failure_text.dart';
import 'package:synapse/core/licence/presentation/widgets/licence_write_scope.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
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
import 'package:synapse/features/patients/domain/entities/family_role.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/patients/presentation/manager/join_family_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/watch_patients_cubit.dart';
import 'package:synapse/features/patients/presentation/patients_factory.dart';
import 'package:synapse/features/patients/presentation/widgets/family_panel.dart';
import 'package:synapse/features/patients/presentation/widgets/register_patient_sheet.dart';

/// Opens the "add a family member" sheet for [patientId]. Returns true when someone was added.
Future<bool?> showAddFamilyMemberSheet(
  BuildContext context, {
  required PatientsFactory factory,
  required String patientId,
  bool canCreate = false,
}) {
  return showAppSideSheet<bool>(
    context,
    builder: (_) => MultiBlocProvider(
      providers: <BlocProvider<dynamic>>[
        BlocProvider<JoinFamilyCubit>(create: (_) => factory.createJoinFamilyCubit()),
        BlocProvider<WatchPatientsCubit>(create: (_) => factory.createSearchCubit()..watch()),
      ],
      child: AddFamilyMemberSheet(patientId: patientId, factory: factory, canCreate: canCreate),
    ),
  );
}

/// Pick an existing patient (or register a new one), choose the relation, save.
class AddFamilyMemberSheet extends StatefulWidget {
  const AddFamilyMemberSheet({
    required this.patientId,
    required this.factory,
    this.canCreate = false,
    super.key,
  });

  /// May register a brand-new patient from here (permission `patients.create`).
  final bool canCreate;

  final String patientId;
  final PatientsFactory factory;

  @override
  State<AddFamilyMemberSheet> createState() => _AddFamilyMemberSheetState();
}

class _AddFamilyMemberSheetState extends State<AddFamilyMemberSheet> {
  final TextEditingController _search = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  PatientSummaryEntity? _picked;
  FamilyRole _role = FamilyRole.other;

  late final DraftHandle _draft = DraftHandle(
    hasContent: () => _picked != null,
    discard: () {
      if (mounted) {
        Navigator.of(context).pop();
      }
    },
  );
  DraftRegistry? _drafts;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _drafts ??= DraftScope.maybeOf(context)?..add(_draft);
  }

  @override
  void dispose() {
    _drafts?.remove(_draft);
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  Future<void> _close() async {
    if (context.read<JoinFamilyCubit>().state is SavingJoinFamilyState) {
      return;
    }
    if (_picked != null) {
      final bool discard = await showAppConfirm(
        context,
        title: PatientsStrings.discardTitle.tr(),
        body: PatientsStrings.discardBody.tr(),
        confirmLabel: PatientsStrings.discardConfirm.tr(),
        cancelLabel: PatientsStrings.discardKeep.tr(),
        danger: true,
      );
      if (!discard || !mounted) {
        return;
      }
    }
    Navigator.of(context).pop();
  }

  Future<void> _registerNew() async {
    if (!widget.canCreate || !LicenceWriteScope.canWriteNow(context)) {
      return;
    }
    final RegisterSheetResult? result = await showRegisterPatientSheet(
      context,
      factory: widget.factory,
      initialName: _search.text.trim(),
    );
    if (!mounted || result == null) {
      return;
    }
    final String? id = result.patient?.id ?? result.existingPatientId;
    if (id == null || id == widget.patientId) {
      return;
    }
    final PatientSummaryEntity? p = result.patient == null
        ? null
        : PatientSummaryEntity(
            id: result.patient!.id,
            code: result.patient!.code,
            fullName: result.patient!.fullName,
            phone: result.patient!.phone,
            updatedAt: result.patient!.updatedAt,
            birthDate: result.patient!.birthDate,
          );
    if (p != null) {
      setState(() => _picked = p);
    } else {
      _search.text = '';
      context.read<WatchPatientsCubit>().watch();
    }
  }

  void _save() {
    final JoinFamilyCubit cubit = context.read<JoinFamilyCubit>();
    if (cubit.state is SavingJoinFamilyState || !LicenceWriteScope.canWriteNow(context)) {
      return;
    }
    final PatientSummaryEntity? p = _picked;
    if (p == null) {
      _searchFocus.requestFocus();
      return;
    }
    cubit.join(patientId: widget.patientId, relativeId: p.id, role: _role.value);
  }

  void _onState(BuildContext context, JoinFamilyState state) {
    if (state is DoneJoinFamilyState) {
      AppToast.show(context, message: PatientsStrings.familyAdded.tr(), tone: AppTone.success);
      Navigator.of(context).pop(true);
    } else if (state is FailureJoinFamilyState) {
      AppToast.show(context, message: state.failure.messageKey.trMessage(), tone: AppTone.danger);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final PatientSummaryEntity? picked = _picked;
    return BlocConsumer<JoinFamilyCubit, JoinFamilyState>(
      listener: _onState,
      builder: (BuildContext context, JoinFamilyState state) {
        final bool saving = state is SavingJoinFamilyState;
        return CallbackShortcuts(
          bindings: <ShortcutActivator, VoidCallback>{
            const SingleActivator(LogicalKeyboardKey.enter, control: true): _save,
          },
          child: AppSideSheet(
            title: PatientsStrings.familyAddTitle.tr(),
            closeTooltip: PatientsStrings.close.tr(),
            onCloseRequested: _close,
            footer: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: <Widget>[
                AppButton(
                  key: const ValueKey<String>('family_cancel'),
                  label: PatientsStrings.cancel.tr(),
                  variant: AppButtonVariant.ghost,
                  onPressed: _close,
                ),
                if (LicenceWriteScope.canWrite(context)) ...<Widget>[
                  const SizedBox(width: AppSizes.s8),
                  AppButton(
                    key: const ValueKey<String>('family_save'),
                    label: PatientsStrings.familySaveAdd.tr(),
                    isLoading: saving,
                    onPressed: picked == null ? null : _save,
                  ),
                ],
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (picked == null) ..._searchStep(context) else ..._pickedStep(context, picked, c),
              ],
            ),
          ),
        );
      },
    );
  }

  List<Widget> _searchStep(BuildContext context) {
    final AppColors c = context.colors;
    return <Widget>[
      AppTextField(
        key: const ValueKey<String>('family_search'),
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
              state.failure.messageKey.trMessage(),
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
                  key: ValueKey<String>('family_result_${p.id}'),
                  title: p.fullName,
                  subtitle: AppPhoneText(p.phone),
                  onPressed: () => setState(() => _picked = p),
                ),
            ],
          );
        },
      ),
      const SizedBox(height: AppSizes.s12),
      if (widget.canCreate && LicenceWriteScope.canWrite(context))
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppButton(
            key: const ValueKey<String>('family_register_new'),
            label: PatientsStrings.familyRegisterNew.tr(),
            icon: AppIcons.add,
            variant: AppButtonVariant.ghost,
            onPressed: _registerNew,
          ),
        ),
    ];
  }

  List<Widget> _pickedStep(BuildContext context, PatientSummaryEntity picked, AppColors c) {
    return <Widget>[
      Row(
        children: <Widget>[
          Expanded(
            child: Text(
              PatientsStrings.familyPicked.tr(args: <String>[picked.fullName]),
              style: context.type.title,
            ),
          ),
          AppButton(
            key: const ValueKey<String>('family_change'),
            label: PatientsStrings.familyChange.tr(),
            variant: AppButtonVariant.ghost,
            onPressed: () => setState(() => _picked = null),
          ),
        ],
      ),
      const SizedBox(height: AppSizes.s16),
      Text(PatientsStrings.familyRoleLabel.tr(), style: context.type.label),
      const SizedBox(height: AppSizes.s8),
      Wrap(
        spacing: AppSizes.s8,
        runSpacing: AppSizes.s8,
        children: <Widget>[
          for (final FamilyRole r in FamilyRole.values)
            AppChip(
              key: ValueKey<String>('family_role_${r.value}'),
              label: familyRoleKey(r).tr(),
              selected: r == _role,
              onPressed: () => setState(() => _role = r),
            ),
        ],
      ),
    ];
  }
}
