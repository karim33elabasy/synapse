import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/strings/task_strings.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/features/call_items/domain/call_item.dart';
import 'package:synapse/features/doctors/presentation/widgets/period_dialog.dart' show clockText;

/// Why reception phones, in plain words: "Dr Sara is not available".
String callItemWhy(CallItem c) =>
    TaskStrings.changeCallWhy.tr(args: <String>[c.doctorName ?? c.appointment.doctorName ?? '']);

/// What to tell the patient: cancelled, sent home, now with Dr X at 10:30, moved to Mon 3 Dec…
String callItemChange(BuildContext context, CallItem c) {
  final String name = c.newDoctorName ?? '';
  return switch (c.change) {
    CallChange.cancelled => DoctorsStrings.dayResCancelled.tr(),
    CallChange.sentHome => DoctorsStrings.dayResHome.tr(),
    CallChange.otherDoctor =>
      c.newStartsMin != null
          ? DoctorsStrings.dayResDoctorAt.tr(args: <String>[name, clockText(c.newStartsMin!)])
          : DoctorsStrings.dayResDoctor.tr(args: <String>[name]),
    CallChange.later => DoctorsStrings.dayResLater.tr(
      args: <String>[
        <String>[
          if (DateTime.tryParse(c.newDate ?? '') != null)
            AppFormat.date(DateTime.parse(c.newDate!), context.locale.languageCode),
          if (c.newStartsMin != null) clockText(c.newStartsMin!),
        ].join(' · '),
      ],
    ),
    CallChange.notChanged => TaskStrings.changeCallNotChanged.tr(),
  };
}
