import 'package:equatable/equatable.dart';
import 'package:synapse/core/db/cols/contacts_cols.dart';
import 'package:synapse/core/utils/age_util.dart';
import 'package:synapse/features/patients/domain/entities/merge_request.dart';
import 'package:synapse/features/patients/domain/entities/patient_entity.dart';

enum MergeBlockerKind { sameRecord, alreadyMerged, openTicket }

class MergeBlocker extends Equatable {
  const MergeBlocker(this.kind, {this.patientId});
  final MergeBlockerKind kind;

  /// The patient the blocker is about (for an open ticket).
  final String? patientId;

  @override
  List<Object?> get props => <Object?>[kind, patientId];
}

/// One field that differs between the two records.
class MergeField extends Equatable {
  const MergeField({required this.name, required this.survivor, required this.merged});

  /// A `contacts` column name.
  final String name;
  final String? survivor;
  final String? merged;

  @override
  List<Object?> get props => <Object?>[name, survivor, merged];
}

/// Pure rules for folding a duplicate patient into the older record (spec 009 DC §2).
abstract class MergeRule {
  /// Ticket statuses that block a merge (the same set the server checks).
  static const Set<String> openTicket = <String>{'waiting', 'called', 'in_room'};

  static const String oldPhoneNote = 'Old phone: ';

  /// Fields the desk may choose between, in the order shown.
  static const List<String> fieldNames = <String>[
    ContactsCols.fullName,
    ContactsCols.phoneE164,
    ContactsCols.phone2,
    ContactsCols.gender,
    ContactsCols.birthDate,
    ContactsCols.area,
    ContactsCols.nationalId,
    ContactsCols.email,
    ContactsCols.notes,
  ];

  /// Id of the older record, by `(createdAt, id)`.
  static String survivor(PatientEntity a, PatientEntity b) => _older(a, b) ? a.id : b.id;

  static bool _older(PatientEntity a, PatientEntity b) {
    final int c = a.createdAt.compareTo(b.createdAt);
    return c != 0 ? c < 0 : a.id.compareTo(b.id) <= 0;
  }

  /// [openTickets] maps a patient id to the status of one of its tickets, if any.
  static List<MergeBlocker> blockers(
    PatientEntity a,
    PatientEntity b,
    Map<String, String> openTickets,
  ) {
    if (a.id == b.id) {
      return const <MergeBlocker>[MergeBlocker(MergeBlockerKind.sameRecord)];
    }
    return <MergeBlocker>[
      if (a.isMerged) MergeBlocker(MergeBlockerKind.alreadyMerged, patientId: a.id),
      if (b.isMerged) MergeBlocker(MergeBlockerKind.alreadyMerged, patientId: b.id),
      for (final PatientEntity p in <PatientEntity>[a, b])
        if (openTickets[p.id] case final String s when openTicket.contains(s))
          MergeBlocker(MergeBlockerKind.openTicket, patientId: p.id),
    ];
  }

  static String? _value(PatientEntity p, String field) => switch (field) {
    ContactsCols.fullName => p.fullName,
    ContactsCols.phoneE164 => p.phone,
    ContactsCols.phone2 => p.phone2,
    ContactsCols.gender => p.gender?.value,
    ContactsCols.birthDate => p.birthDate == null ? null : AgeUtil.toDateText(p.birthDate!),
    ContactsCols.area => p.area,
    ContactsCols.nationalId => p.nationalId,
    ContactsCols.email => p.email,
    ContactsCols.notes => p.notes,
    _ => null,
  };

  static String? _clean(String? v) => v == null || v.trim().isEmpty ? null : v;

  /// Fields that differ. The survivor's value is the default; equal fields are left out.
  static List<MergeField> fields(PatientEntity survivor, PatientEntity merged) {
    return <MergeField>[
      for (final String f in fieldNames)
        if (_clean(_value(survivor, f)) != _clean(_value(merged, f)))
          MergeField(
            name: f,
            survivor: _clean(_value(survivor, f)),
            merged: _clean(_value(merged, f)),
          ),
    ];
  }

  /// Longest notes the server keeps (`merge_contacts` cuts to the same length).
  static const int maxNotes = 2000;

  /// The column values the survivor ends with, the same as the server's `merge_contacts`
  /// computes them. The primary phone that loses is never lost: it moves to `phone2` when that
  /// is empty, otherwise into the notes as "Old phone: ...".
  static Map<String, Object?> apply(
    PatientEntity survivor,
    PatientEntity merged,
    Map<String, MergeSide> choices,
  ) {
    String? pick(String f) {
      final String? s = _clean(_value(survivor, f));
      final String? m = _clean(_value(merged, f));
      return switch (choices[f]) {
        MergeSide.merged => m,
        _ => s,
      };
    }

    final Map<String, Object?> out = <String, Object?>{
      for (final String f in fieldNames) f: pick(f),
    };
    final String? kept = out[ContactsCols.phoneE164] as String?;
    String? phone2 = out[ContactsCols.phone2] as String?;
    String? notes = out[ContactsCols.notes] as String?;
    final String? dropped = _clean(
      choices[ContactsCols.phoneE164] == MergeSide.merged ? survivor.phone : merged.phone,
    );
    if (dropped != null && dropped != kept && dropped != phone2) {
      if (phone2 == null) {
        phone2 = dropped;
      } else {
        final String joined = '${notes ?? ''}\n$oldPhoneNote$dropped'.trim();
        notes = joined.length > maxNotes ? joined.substring(0, maxNotes) : joined;
      }
    }
    out[ContactsCols.phone2] = phone2;
    out[ContactsCols.notes] = notes;
    // A family survives the merge: the survivor keeps its own, else takes the merged one's.
    out[ContactsCols.familyId] = survivor.familyId ?? merged.familyId;
    return out;
  }

  /// Merge id: the same on every PC for the same two roots.
  static String mergeKey(String a, String b) {
    final String x = a.toLowerCase();
    final String y = b.toLowerCase();
    return 'merge${x.compareTo(y) <= 0 ? '$x$y' : '$y$x'}';
  }
}
