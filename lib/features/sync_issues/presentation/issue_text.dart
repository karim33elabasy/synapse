import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:synapse/core/auth/system_member.dart';
import 'package:synapse/core/currency/minor_units.dart';
import 'package:synapse/core/strings/sync_strings.dart';
import 'package:synapse/core/sync/domain/entities/sync_issue_entity.dart';
import 'package:synapse/core/utils/app_format.dart';

/// The words for one refused change, shared by the list and the sheet.
abstract final class IssueText {
  /// "Appointment · Added": what kind of record and what was done to it.
  static String title(SyncIssueEntity i) => SyncStrings.itemTitle.tr(
    args: <String>[SyncStrings.tableKey(i.table).tr(), SyncStrings.opKey(i.op).tr()],
  );

  /// Which one, when it is known: the patient, the amount, the day. Empty when nothing is known.
  static String subject(BuildContext context, SyncIssueEntity i) {
    final List<String> parts = <String>[];
    final String who = (i.patientName ?? i.patientCode ?? '').trim();
    if (who.isNotEmpty) {
      parts.add(who);
    }
    final int? minor = i.amountMinor;
    if (minor != null) {
      parts.add(SyncStrings.amountOf.tr(args: <String>[formatMinor(minor, 'EGP')]));
    }
    final String? on = day(context, i.onDate);
    if (on != null) {
      parts.add(SyncStrings.onDate.tr(args: <String>[on]));
    }
    return parts.join(' · ');
  }

  /// A day or a time as written by the app (ISO), in the member's language; the text itself when it
  /// is not a date.
  static String? day(BuildContext context, String? raw) {
    if (raw == null || raw.isEmpty) {
      return null;
    }
    final DateTime? at = DateTime.tryParse(raw);
    if (at == null) {
      return raw;
    }
    final String lang = context.locale.languageCode;
    final bool hasTime = raw.contains('T') || raw.contains(' ');
    final DateTime shown = hasTime ? at.toLocal() : at;
    return hasTime
        ? '${AppFormat.date(shown, lang)}, ${AppFormat.time(shown, lang)}'
        : AppFormat.date(shown, lang);
  }

  static String when(BuildContext context, DateTime? at) => at == null
      ? '—'
      : '${AppFormat.date(at.toLocal(), context.locale.languageCode)}, ${AppFormat.time(at.toLocal(), context.locale.languageCode)}';

  /// Why, in plain words.
  static String reason(SyncIssueEntity i) =>
      SyncStrings.plainReasonKey(i.reasonCode, i.serverCode).tr();

  static String next(SyncIssueEntity i) => SyncStrings.nextKey(i.reasonCode, i.serverCode).tr();

  /// The code for support: the clinic's own, else the reason's.
  static String code(SyncIssueEntity i) =>
      (i.serverCode ?? '').trim().isNotEmpty ? i.serverCode!.trim() : i.reasonCode;

  /// The name of the person who made it; a system member reads as such.
  static String who(SyncIssueEntity i) =>
      (i.memberName ?? '').isEmpty ? SyncStrings.sheetSomeone.tr() : memberNameLabel(i.memberName!);
}
