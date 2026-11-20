import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:synapse/core/strings/report_strings.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/features/reports/domain/report_spec.dart';
import 'package:synapse/features/reports/presentation/report_text.dart';

/// The words of a date choice.
String presetLabel(ReportPeriodPreset p) => switch (p) {
  ReportPeriodPreset.today => ReportStrings.periodToday,
  ReportPeriodPreset.thisWeek => ReportStrings.periodWeek,
  ReportPeriodPreset.thisMonth => ReportStrings.periodMonth,
  ReportPeriodPreset.lastMonth => ReportStrings.periodLastMonth,
  ReportPeriodPreset.custom => ReportStrings.periodCustom,
};

/// The words of a grouping.
String groupLabel(ReportGroupBy g) => switch (g) {
  ReportGroupBy.day => ReportStrings.groupDay,
  ReportGroupBy.month => ReportStrings.groupMonth,
  ReportGroupBy.method => ReportStrings.groupMethod,
  ReportGroupBy.doctor => ReportStrings.groupDoctor,
  ReportGroupBy.service => ReportStrings.groupService,
  ReportGroupBy.category => ReportStrings.groupCategory,
  ReportGroupBy.branch => ReportStrings.groupBranch,
  ReportGroupBy.source => ReportStrings.groupSource,
  ReportGroupBy.hour => ReportStrings.groupHour,
  ReportGroupBy.weekday => ReportStrings.groupWeekday,
};

/// The heading of a group of reports in the list.
String sectionLabel(ReportSection s) => switch (s) {
  ReportSection.money => ReportStrings.sectionMoney,
  ReportSection.patients => ReportStrings.sectionPatients,
  ReportSection.control => ReportStrings.sectionControl,
};

IconData sectionIcon(ReportSection s) => switch (s) {
  ReportSection.money => AppIcons.money,
  ReportSection.patients => AppIcons.patients,
  ReportSection.control => AppIcons.privacy,
};

/// Each report's own icon.
IconData reportIcon(String id) => switch (id) {
  'daily_summary' => AppIcons.today,
  'income' => AppIcons.wallet,
  'expenses_net' => AppIcons.receipt,
  'doctors' => AppIcons.doctors,
  'services' => AppIcons.tasks,
  'cash_days' => AppIcons.money,
  'debts' => AppIcons.warning,
  'patients' => AppIcons.patients,
  'appointments' => AppIcons.calendar,
  'activity' => AppIcons.history,
  _ => AppIcons.reports,
};

/// "1 Nov 2026 – 20 Nov 2026", or one day.
String periodText(ReportPeriod p, ReportText text) {
  final String a = text.date(p.fromDay);
  return p.isOneDay ? a : ReportStrings.periodRange.tr(args: <String>[a, text.date(p.toDay)]);
}
