import 'package:equatable/equatable.dart';

/// A coloured tag a clinic defines ("VIP", "Often late").
class PatientFlag extends Equatable {
  const PatientFlag({
    required this.id,
    required this.name,
    this.nameI18n = const <String, String>{},
    this.colorIndex = 0,
    this.isActive = true,
    this.sort = 0,
  });

  final String id;

  /// 1 to 30 characters.
  final String name;
  final Map<String, String> nameI18n;

  /// 0 to 7, an index into the tag palette.
  final int colorIndex;
  final bool isActive;
  final int sort;

  String nameFor(String languageCode) {
    final String? t = nameI18n[languageCode];
    return t == null || t.trim().isEmpty ? name : t;
  }

  @override
  List<Object?> get props => <Object?>[id, name, nameI18n, colorIndex, isActive, sort];
}

/// A flag put on one patient.
class ContactFlag extends Equatable {
  const ContactFlag({required this.id, required this.contactId, required this.flagId});

  final String id;
  final String contactId;
  final String flagId;

  @override
  List<Object?> get props => <Object?>[id, contactId, flagId];
}
