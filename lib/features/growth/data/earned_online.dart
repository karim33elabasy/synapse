import 'package:synapse/features/growth/domain/entities/earned_row.dart';
import 'package:synapse/features/growth/domain/entities/earned_summary.dart';

/// Reads the server's `growth_earned` answer (specs/019 server contract) into the same entities the PC builds.
abstract final class EarnedOnline {
  static int _int(Object? v) =>
      v is int ? v : (v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0);

  static int? _intOrNull(Object? v) => v == null ? null : _int(v);

  static Map<String, dynamic> _map(Object? v) =>
      v is Map<String, dynamic> ? v : const <String, dynamic>{};

  static EarnedSummary summary(Map<String, dynamic> j) {
    final Map<String, dynamic> parts = _map(j['parts']);
    return EarnedSummary(
      parts: <EarnedPart, EarnedFigure>{
        for (final EarnedPart p in EarnedPart.values)
          p: EarnedFigure(
            amountMinor: _int(_map(parts[p.key])['amount_minor']),
            people: _int(_map(parts[p.key])['people']),
            stillCounting: _map(parts[p.key])['still_counting'] == true,
          ),
      },
      totalPeople: _int(_map(j['total'])['people']),
      spendAdsMinor: _intOrNull(j['spend_ads_minor']),
      messageCostMinor: _intOrNull(j['message_cost_minor']),
      messageUsdMicro: _int(j['message_usd_micro']),
      messageRate: switch (j['message_rate']) {
        'month' => MessageRate.ofTheMonth,
        'last_month' => MessageRate.lastMonth,
        'missing' => MessageRate.missing,
        _ => MessageRate.none,
      },
    );
  }

  static EarnedSource _source(Map<String, dynamic> m, String kind) => EarnedSource(
    kind: kind,
    ref: '${m['ref'] ?? m['flow_id'] ?? ''}',
    nameEn: '${m['name_en'] ?? ''}',
    nameAr: '${m['name_ar'] ?? ''}',
  );

  static List<EarnedPerson> people(Map<String, dynamic> j) {
    final Object? list = j['people'];
    if (list is! List) {
      return const <EarnedPerson>[];
    }
    return <EarnedPerson>[
      for (final Object? x in list)
        () {
          final Map<String, dynamic> p = _map(x);
          final String id = '${p['contact_id']}';
          return EarnedPerson(
            contactId: id,
            code: p['code'] as String?,
            name: '${p['name'] ?? ''}',
            parts: <EarnedPart, int>{
              for (final MapEntry<String, dynamic> e in _map(p['parts']).entries)
                if (EarnedPart.of(e.key) != null) EarnedPart.of(e.key)!: _int(e.value),
            },
            rows: <EarnedRow>[
              for (final Object? r in (p['payments'] as List<Object?>?) ?? const <Object?>[])
                () {
                  final Map<String, dynamic> m = _map(r);
                  final String kind = '${m['source_kind'] ?? 'run'}';
                  return EarnedRow(
                    paymentId: '${m['payment_id']}',
                    contactId: id,
                    paidAt: DateTime.parse('${m['paid_at']}').toUtc(),
                    kind: '${m['kind']}',
                    amountMinor: _int(m['amount_minor']),
                    part: EarnedPart.of(m['part'] as String?),
                    source: _source(<String, dynamic>{
                      'ref': m['source_ref'],
                      'name_en': m['source_label'],
                      'name_ar': m['source_label_ar'],
                    }, kind),
                    also: <EarnedSource>[
                      for (final Object? a in (m['also'] as List<Object?>?) ?? const <Object?>[])
                        _source(_map(a), 'run'),
                    ],
                  );
                }(),
            ],
          );
        }(),
    ];
  }
}
