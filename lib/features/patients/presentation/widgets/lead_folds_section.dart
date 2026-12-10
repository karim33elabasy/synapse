import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/patients/domain/entities/lead_fold.dart';
import 'package:synapse/features/patients/presentation/manager/person_crm_cubit.dart';

/// "Linked conversations" on a patient file: the WhatsApp / Inbox conversations that were joined to this
/// patient, each with **Unlink** (for a link made in error). Needs the internet and `patients.merge`; shows
/// nothing when there is nothing to undo.
class LeadFoldsSection extends StatefulWidget {
  const LeadFoldsSection({required this.patientId, super.key});

  final String patientId;

  @override
  State<LeadFoldsSection> createState() => _LeadFoldsSectionState();
}

class _LeadFoldsSectionState extends State<LeadFoldsSection> {
  List<LeadFold> _folds = const <LeadFold>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final List<LeadFold> folds = await context.read<PersonCrmCubit>().leadFolds(widget.patientId);
    if (mounted) {
      setState(() => _folds = folds);
    }
  }

  Future<void> _unlink(LeadFold fold) async {
    final PersonCrmCubit crm = context.read<PersonCrmCubit>();
    final TextEditingController reason = TextEditingController();
    final bool? go = await showAppDialog<bool>(
      context,
      builder: (BuildContext dialog) => StatefulBuilder(
        builder: (BuildContext context, void Function(void Function()) set) => AppDialog(
          title: PatientsStrings.leadFoldDialogTitle.tr(args: <String>[fold.leadName]),
          body: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.s12,
            children: <Widget>[
              Text(PatientsStrings.leadFoldDialogBody.tr()),
              AppTextField(
                key: const ValueKey<String>('unlink_reason'),
                controller: reason,
                autofocus: true,
                label: PatientsStrings.leadFoldReason.tr(),
                onChanged: (_) => set(() {}),
              ),
            ],
          ),
          actions: <Widget>[
            AppButton(
              label: CommonStrings.cancel.tr(),
              variant: AppButtonVariant.ghost,
              onPressed: () => Navigator.of(dialog).pop(false),
            ),
            AppButton(
              key: const ValueKey<String>('unlink_confirm'),
              label: PatientsStrings.leadFoldUnlink.tr(),
              variant: AppButtonVariant.danger,
              onPressed: reason.text.trim().length < 3
                  ? null
                  : () => Navigator.of(dialog).pop(true),
            ),
          ],
        ),
      ),
    );
    final String why = reason.text.trim();
    reason.dispose();
    if (go != true || !mounted) {
      return;
    }
    final Failure? f = await crm.unlinkLead(fold.mergeId, reason: why);
    if (!mounted) {
      return;
    }
    AppToast.show(
      context,
      message: f == null ? PatientsStrings.leadFoldDone.tr() : f.messageKey.tr(),
      tone: f == null ? AppTone.success : AppTone.danger,
    );
    if (f == null) {
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_folds.isEmpty) {
      return const SizedBox.shrink();
    }
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final String lang = Localizations.localeOf(context).languageCode;
    return Padding(
      key: const ValueKey<String>('lead_folds_section'),
      padding: const EdgeInsetsDirectional.only(top: AppSizes.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(PatientsStrings.leadFoldTitle.tr(), style: t.bodyStrong),
          for (final LeadFold f in _folds)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: AppSizes.s8),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(f.leadName, style: t.body),
                        Text(
                          (f.automatic
                                  ? PatientsStrings.leadFoldAuto
                                  : PatientsStrings.leadFoldDesk)
                              .tr(
                                args: <String>[
                                  f.mergedAt == null
                                      ? '-'
                                      : AppFormat.date(f.mergedAt!.toLocal(), lang),
                                ],
                              ),
                          style: t.caption.copyWith(color: c.textMuted),
                        ),
                      ],
                    ),
                  ),
                  AppButton(
                    key: ValueKey<String>('unlink_${f.mergeId}'),
                    label: PatientsStrings.leadFoldUnlink.tr(),
                    variant: AppButtonVariant.secondary,
                    onPressed: () => _unlink(f),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
