import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/strings/task_strings.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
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

/// Where the patient is now, in a few words: "Cancelled", "Sent home", "Now with Dr Y at 10:30",
/// "Moved to Mon 3 Dec · 10:30".
String callItemNow(BuildContext context, CallItem c) => switch (c.change) {
  CallChange.cancelled => TaskStrings.changeCallNowCancelled.tr(),
  CallChange.sentHome => TaskStrings.changeCallNowHome.tr(),
  _ => callItemChange(context, c),
};

/// The call dialog's top line: the patient and where they are now.
String callItemHeadline(BuildContext context, CallItem c) => <String>[
  if ((c.appointment.patientName ?? '').isNotEmpty) c.appointment.patientName!,
  callItemNow(context, c),
].join(' · ');

/// The booking as it was: "Was: Dr X · 5:00 pm" (with its day when it is not [today], the clinic's day). Null when
/// nothing is known of it.
String? callItemWas(BuildContext context, CallItem c, {required DateTime today}) {
  final AppointmentEntity a = c.appointment;
  // Items opened before the old time was kept: a cancelled or sent-home booking did not move.
  final bool unmoved =
      c.change == CallChange.cancelled ||
      c.change == CallChange.sentHome ||
      c.change == CallChange.notChanged;
  final DateTime? day = DateTime.tryParse(c.wasDate ?? (unmoved ? a.date : ''));
  final bool sameDay =
      day != null && day.year == today.year && day.month == today.month && day.day == today.day;
  final int? min = c.wasStartsMin ?? (c.wasDate == null && unmoved ? a.startsMin : null);
  final List<String> parts = <String>[
    if ((c.doctorName ?? '').isNotEmpty) c.doctorName!,
    if (day != null && !sameDay) AppFormat.date(day, context.locale.languageCode),
    if (min != null) clockText(min),
  ];
  return parts.isEmpty ? null : TaskStrings.changeCallWas.tr(args: <String>[parts.join(' · ')]);
}
