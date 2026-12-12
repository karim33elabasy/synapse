import 'package:equatable/equatable.dart';

/// How full the clinic's storage is (spec 025): the share it uses and what the server counted by kind.
enum StorageLevel {
  /// Under 80%.
  ok,

  /// 80% or more, not yet full: "almost full".
  warning,

  /// At the limit: new uploads are refused.
  full,
}

/// `org_storage_usage`: bytes used by kind (website media, bill photos, patient files, brand files, other) against the
/// clinic's limit. Money-free and patient-free: only sizes.
class StorageUsage extends Equatable {
  const StorageUsage({
    required this.siteMedia,
    required this.billPhotos,
    this.patientFiles = 0,
    required this.brand,
    required this.other,
    required this.total,
    required this.limit,
  });

  final int siteMedia;
  final int billPhotos;

  /// Patient files (X-rays, photos, consents) on R2.
  final int patientFiles;
  final int brand;
  final int other;
  final int total;
  final int limit;

  /// Share of the limit used, 0 to 1 (1 when there is no limit to measure against).
  double get share => limit <= 0 ? 1 : (total / limit).clamp(0.0, 1.0);

  /// Whole percent used, rounded down so "80" is only shown at 80%.
  int get percent => limit <= 0 ? 100 : (total * 100 ~/ limit).clamp(0, 100);

  StorageLevel get level {
    if (limit <= 0 || total >= limit) {
      return StorageLevel.full;
    }
    return total * 100 >= limit * 80 ? StorageLevel.warning : StorageLevel.ok;
  }

  /// The server's answer, or null when it is not the shape of `org_storage_usage`.
  static StorageUsage? fromJson(Object? json) {
    if (json is! Map) {
      return null;
    }
    int? n(String k) => (json[k] is num) ? (json[k] as num).toInt() : null;
    final int? total = n('total');
    final int? limit = n('limit');
    if (total == null || limit == null) {
      return null;
    }
    return StorageUsage(
      siteMedia: n('site_media') ?? 0,
      billPhotos: n('bill_photos') ?? 0,
      patientFiles: n('patient_files') ?? 0,
      brand: n('brand') ?? 0,
      other: n('other') ?? 0,
      total: total,
      limit: limit,
    );
  }

  @override
  List<Object?> get props => <Object?>[
    siteMedia,
    billPhotos,
    patientFiles,
    brand,
    other,
    total,
    limit,
  ];
}
