import 'package:synapse/core/strings/audit_strings.dart';
import 'package:synapse/core/strings/report_strings.dart';
import 'package:synapse/features/reports/domain/report_source.dart';
import 'package:synapse/features/reports/domain/report_spec.dart';
import 'package:synapse/features/reports/domain/specs/spec_kit.dart';

/// The activity log (FR-023): who did what and when, with the reason, newest first, from
/// `audit_log`. Filters by member and action.
class ActivitySpec extends ReportSpec<AuditPage> {
  const ActivitySpec();

  @override
  String get id => 'activity';

  @override
  String get titleKey => ReportStrings.activityTitle;

  @override
  String get hintKey => ReportStrings.activityHint;

  @override
  ReportSection get section => ReportSection.control;

  @override
  Set<ReportFilterKind> get filters => const <ReportFilterKind>{
    ReportFilterKind.member,
    ReportFilterKind.action,
  };

  /// The most rows one report shows; the newest are kept.
  static const int limit = 2000;

  @override
  Future<AuditPage> query(ReportSource source, ReportFilter f) =>
      source.audit(f.fromDay, f.toDay, memberId: f.memberId, action: f.action, limit: limit);

  @override
  ReportTable toRows(AuditPage page, ReportFilter f) {
    return ReportTable(
      columns: const <ReportColumn>[
        ReportColumn('at', ReportStrings.colWhen, ReportColumnKind.dateTime),
        ReportColumn('who', ReportStrings.colWho, ReportColumnKind.text),
        ReportColumn('what', ReportStrings.colWhat, ReportColumnKind.text),
        ReportColumn('action', ReportStrings.colAction, ReportColumnKind.text),
        ReportColumn('reason', ReportStrings.colReason, ReportColumnKind.text),
      ],
      rows: <ReportRow>[
        for (final AuditFact a in page.rows)
          ReportRow(<Object?>[
            a.at,
            nameOf(page.names.members, a.memberId, ReportStrings.noMember),
            _plain(AuditStrings.entityLabelKey(a.entity), a.entity),
            _plain(AuditStrings.actionLabelKey(a.action), a.action),
            a.reason == null || a.reason!.isEmpty ? null : ReportLabel.text(a.reason!),
          ]),
      ],
      totals: ReportRow(<Object?>[
        ReportLabel.key(ReportStrings.rowsCount, args: <String>['${page.rows.length}']),
        null,
        null,
        null,
        null,
      ]),
      truncated: page.more,
    );
  }

  /// Plain words for an id, or the id itself where none are written yet.
  static ReportLabel _plain(String? key, String raw) =>
      key == null ? ReportLabel.text(raw) : ReportLabel.key(key);
}
