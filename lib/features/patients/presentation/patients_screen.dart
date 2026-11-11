import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_page_header.dart';

/// First version: header and the first-use empty state. Registration arrives in US2.
class PatientsScreen extends StatelessWidget {
  const PatientsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppPageHeader(
          title: PatientsStrings.title.tr(),
          primaryAction: AppButton(
            label: PatientsStrings.newPatient.tr(),
            icon: AppIcons.add,
            shortcutHint: 'F2',
            onPressed: () {},
          ),
        ),
        Expanded(
          child: AppEmptyState(
            icon: AppIcons.emptyPatients,
            title: PatientsStrings.emptyTitle.tr(),
            body: PatientsStrings.emptyBody.tr(),
          ),
        ),
      ],
    );
  }
}
