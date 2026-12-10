import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/patient_files_strings.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/features/patient_files/presentation/add_patient_file_dialog.dart';
import 'package:synapse/features/patient_files/presentation/patient_file_viewer.dart';
import 'package:synapse/features/patient_files/presentation/patient_files_cubit.dart';

/// The person card's two buttons for files (specs/031 W-12): "Files (n)" opens the viewer on the newest, "File" adds
/// one (a photo from the camera on a tablet, a file on a PC). Gives itself its cubit; nothing without files.
class PersonFilesActions extends StatefulWidget {
  const PersonFilesActions({
    required this.contactId,
    required this.create,
    required this.canAdd,
    super.key,
  });

  final String contactId;
  final PatientFilesCubit Function() create;

  /// May add (patients.edit or visits.record) and the licence allows writing.
  final bool canAdd;

  @override
  State<PersonFilesActions> createState() => _PersonFilesActionsState();
}

class _PersonFilesActionsState extends State<PersonFilesActions> {
  late final PatientFilesCubit _cubit = widget.create()..watch(widget.contactId);

  @override
  void didUpdateWidget(PersonFilesActions old) {
    super.didUpdateWidget(old);
    _cubit.watch(widget.contactId);
  }

  @override
  void dispose() {
    unawaited(_cubit.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider<PatientFilesCubit>.value(
      value: _cubit,
      child: BlocBuilder<PatientFilesCubit, PatientFilesState>(
        builder: (BuildContext context, PatientFilesState s) {
          return Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              if (s.files.isNotEmpty)
                AppButton(
                  key: const ValueKey<String>('person_card_files'),
                  label: PatientFilesStrings.cardFiles.counted(s.files.length),
                  icon: AppIcons.image,
                  variant: AppButtonVariant.secondary,
                  onPressed: () => unawaited(
                    showPatientFileViewer(
                      context,
                      files: s.files,
                      index: 0,
                      canEdit: widget.canAdd,
                    ),
                  ),
                ),
              if (widget.canAdd)
                AppButton(
                  key: const ValueKey<String>('person_card_add_file'),
                  label: PatientFilesStrings.cardAdd.tr(),
                  icon: AppIcons.add,
                  variant: AppButtonVariant.secondary,
                  onPressed: () => unawaited(showPatientFileDialog(context, cubit: _cubit)),
                ),
            ],
          );
        },
      ),
    );
  }
}
