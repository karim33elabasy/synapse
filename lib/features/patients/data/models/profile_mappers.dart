import 'dart:convert';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/contacts_cols.dart';
import 'package:synapse/core/utils/age_util.dart';
import 'package:synapse/features/patients/domain/entities/alert_kind.dart';
import 'package:synapse/features/patients/domain/entities/channel_consent.dart';
import 'package:synapse/features/patients/domain/entities/patient_alert.dart';
import 'package:synapse/features/patients/domain/entities/patient_flag.dart';
import 'package:synapse/features/patients/domain/entities/payer.dart';

/// Database row -> entity for the profile extras.
abstract class ProfileMappers {
  static DateTime _time(Object? v) =>
      DateTime.tryParse(v as String? ?? '')?.toUtc() ?? DateTime.utc(1970);

  /// A calendar date as stored (`yyyy-MM-dd`); null stays null.
  static String? dateText(DateTime? d) => d == null
      ? null
      : '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-'
            '${d.day.toString().padLeft(2, '0')}';

  static Map<String, String> _i18n(Object? v) {
    final String s = v as String? ?? '';
    if (s.isEmpty) {
      return const <String, String>{};
    }
    try {
      final Object? d = jsonDecode(s);
      if (d is Map) {
        return <String, String>{
          for (final MapEntry<dynamic, dynamic> e in d.entries)
            if (e.value is String) e.key.toString(): e.value as String,
        };
      }
    } on FormatException {
      // Bad text reads as no translations.
    }
    return const <String, String>{};
  }

  static PatientAlert alert(DbRow r) => PatientAlert(
    id: r[CommonCols.id] as String? ?? '',
    contactId: r[ContactAlertsCols.contactId] as String? ?? '',
    kind: AlertKind.fromValue(r[ContactAlertsCols.kind] as String?) ?? AlertKind.other,
    text: r[ContactAlertsCols.text] as String? ?? '',
    recordedAt: _time(r[ContactAlertsCols.recordedAt]),
    recheckOn: AgeUtil.parseDateText(r[ContactAlertsCols.recheckOn] as String?),
  );

  static Payer payer(DbRow r) => Payer(
    id: r[CommonCols.id] as String? ?? '',
    kind: PayerKind.fromValue(r[PayersCols.kind] as String?) ?? PayerKind.insurance,
    name: r[PayersCols.name] as String? ?? '',
    nameI18n: _i18n(r[PayersCols.nameI18n]),
    isActive: (r[PayersCols.isActive] as int? ?? 1) != 0,
  );

  static PatientFlag flag(DbRow r) => PatientFlag(
    id: r[CommonCols.id] as String? ?? '',
    name: r[PatientFlagsCols.name] as String? ?? '',
    nameI18n: _i18n(r[PatientFlagsCols.nameI18n]),
    colorIndex: r[PatientFlagsCols.colorIndex] as int? ?? 0,
    isActive: (r[PatientFlagsCols.isActive] as int? ?? 1) != 0,
    sort: r[PatientFlagsCols.sort] as int? ?? 0,
  );

  static ContactFlag contactFlag(DbRow r) => ContactFlag(
    id: r[CommonCols.id] as String? ?? '',
    contactId: r[ContactFlagsCols.contactId] as String? ?? '',
    flagId: r[ContactFlagsCols.flagId] as String? ?? '',
  );

  static ChannelConsent consent(DbRow r) => ChannelConsent(
    id: r[CommonCols.id] as String? ?? '',
    channel:
        ConsentChannel.fromValue(r[ChannelConsentsCols.channel] as String?) ?? ConsentChannel.call,
    address: r[ChannelConsentsCols.address] as String? ?? '',
    status: ConsentStatus.fromValue(r[ChannelConsentsCols.status] as String?),
    source: ConsentSource.fromValue(r[ChannelConsentsCols.source] as String?),
    changedAt: _time(r[ChannelConsentsCols.changedAt]),
    changedBy: r[CommonCols.updatedBy] as String?,
  );
}
