import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/strings/booking_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/booking/domain/rules/follow_up_policy.dart';
import 'package:synapse/features/booking/presentation/widgets/follow_up_fields.dart';
import 'package:synapse/features/catalog/domain/entities/department_entity.dart';
import 'package:synapse/features/catalog/presentation/manager/manage_catalog_cubit.dart';

/// The follow-up rule of one specialty: like the clinic, or its own (specs/visit-flow Phase 4).
Future<void> showSpecialtyFollowUpDialog(
  BuildContext context, {
  required DepartmentEntity department,
  required CurrentMember? member,
  required ManageCatalogCubit Function() createCubit,
  required String languageCode,
}) {
  return showDialog<void>(
    context: context,
    barrierColor: context.colors.scrim,
    builder: (_) => _FollowUpDialog(
      department: department,
      member: member,
      createCubit: createCubit,
      languageCode: languageCode,
    ),
  );
}

class _FollowUpDialog extends StatefulWidget {
  const _FollowUpDialog({
    required this.department,
    required this.member,
    required this.createCubit,
    required this.languageCode,
  });

  final DepartmentEntity department;
  final CurrentMember? member;
  final ManageCatalogCubit Function() createCubit;
  final String languageCode;

  @override
  State<_FollowUpDialog> createState() => _FollowUpDialogState();
}

class _FollowUpDialogState extends State<_FollowUpDialog> {
  late FollowUpPolicy? _policy = FollowUpPolicy.fromMap(widget.department.followUp);
  bool _valid = true;
  bool _busy = false;

  Future<void> _save() async {
    if (!_valid) {
      AppToast.show(context, message: BookingStrings.settingsInvalid.tr(), tone: AppTone.danger);
      return;
    }
    setState(() => _busy = true);
    final ManageCatalogCubit cubit = widget.createCubit();
    await cubit.setDepartmentFollowUp(widget.department.id, _policy?.toMap(), widget.member);
    final String? failed = cubit.state.failure?.messageKey;
    await cubit.close();
    if (!mounted) {
      return;
    }
    if (failed != null) {
      setState(() => _busy = false);
      AppToast.show(context, message: failed.tr(), tone: AppTone.danger);
      return;
    }
    AppToast.show(context, message: BookingStrings.settingsSaved.tr(), tone: AppTone.success);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: BookingStrings.fuSpecialtyTitle.tr(
        args: <String>[widget.department.displayName(widget.languageCode)],
      ),
      body: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: FollowUpFields(
            initial: _policy,
            inheritLabel: BookingStrings.fuInheritClinic.tr(),
            inheritHint: BookingStrings.fuInheritClinicHint.tr(),
            onChanged: (FollowUpPolicy? p, {required bool valid}) {
              _policy = p;
              _valid = valid;
            },
          ),
        ),
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.back.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('specialty_follow_up_save'),
          label: BookingStrings.settingsSave.tr(),
          isLoading: _busy,
          onPressed: _busy ? null : () => unawaited(_save()),
        ),
      ],
    );
  }
}
