import 'dart:convert';

import 'package:synapse/core/strings/billing_strings.dart';
import 'package:synapse/core/strings/report_strings.dart';
import 'package:synapse/features/reports/domain/report_spec.dart';

/// Reads the values of local rows for the reports: numbers, text, names in two languages.
abstract final class Rows {
  static int int_(Object? v) => (v as num?)?.toInt() ?? 0;

  static int? intOrNull(Object? v) => (v as num?)?.toInt();

  static String s(Object? v) => (v as String?) ?? '';

  static String? orNull(Object? v) => (v is String && v.isNotEmpty) ? v : null;

  static Map<String, String> names(Object? raw) {
    if (raw is String && raw.isNotEmpty) {
      try {
        final Object? j = jsonDecode(raw);
        if (j is Map) {
          return <String, String>{
            for (final MapEntry<dynamic, dynamic> e in j.entries) '${e.key}': '${e.value}',
          };
        }
      } on FormatException {
        // shown with the stored name
      }
    }
    return const <String, String>{};
  }

  /// A name in two languages from `name` and `name_i18n`, [key]'s words when both are empty.
  static ReportLabel label(Object? name, Object? i18n, {String? key}) {
    final Map<String, String> n = names(i18n);
    final String plain = s(name);
    return ReportLabel.names(ar: n['ar'] ?? plain, en: n['en'] ?? plain, key: key);
  }

  static String methodKey(String code) => switch (code) {
    'cash' => BillingStrings.methodCash,
    'card' => BillingStrings.methodCard,
    'instapay' => BillingStrings.methodInstapay,
    'wallet' => BillingStrings.methodWallet,
    _ => ReportStrings.noMethod,
  };

  /// The SQL with ` AND <column> = ?` for each filter that is set, and its parameters.
  static (String, List<Object?>) where(String sql, List<Object?> args, Map<String, String?> eq) {
    final StringBuffer b = StringBuffer(sql);
    final List<Object?> p = List<Object?>.of(args);
    for (final MapEntry<String, String?> e in eq.entries) {
      if (e.value != null) {
        b.write(' AND ${e.key} = ?');
        p.add(e.value);
      }
    }
    return (b.toString(), p);
  }
}
