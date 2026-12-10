import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/setup_strings.dart';
import 'package:synapse/features/setup/domain/setup_status.dart';
import 'package:synapse/features/setup/presentation/widgets/setup_open_body.dart';

/// Page 5: the doctors and their working hours, filled in on the doctors screen (unchanged).
class DoctorsPage extends StatelessWidget {
  const DoctorsPage({required this.status, required this.onOpen, super.key});

  final SetupStatus status;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final SetupStatus s = status;
    return SetupOpenBody(
      lines: <SetupLine>[
        SetupLine(
          done: s.doctors > 0,
          text: s.doctors > 0
              ? SetupStrings.docCount.counted(s.doctors)
              : SetupStrings.docNone.tr(),
        ),
        if (s.doctors > 0)
          SetupLine(
            done: s.doctorsWithoutHours == 0,
            text: s.doctorsWithoutHours == 0
                ? SetupStrings.docHoursDone.tr()
                : SetupStrings.docHoursMissing.tr(args: <String>['${s.doctorsWithoutHours}']),
          ),
      ],
      buttonKey: 'setup_open_doctors',
      buttonLabel: SetupStrings.docOpen.tr(),
      primary: !s.isPageDone(SetupPage.doctors),
      onOpen: onOpen,
    );
  }
}
