import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:synapse/core/failure/failure.dart';

/// The clinic as patients know it (setup page 1). Saved to the same settings used by receipts,
/// messages and the top bar: `organizations.name`, `brand.{name_en, phone, address}` and the
/// clinic rule `patient_whatsapp`.
class ClinicIdentity extends Equatable {
  const ClinicIdentity({
    required this.name,
    required this.phone,
    this.nameEn = '',
    this.address = '',
    this.whatsapp = '',
  });

  final String name;
  final String nameEn;
  final String phone;
  final String address;

  /// E.164 (`+` and 8–15 digits), or empty for none.
  final String whatsapp;

  static final RegExp _digits = RegExp(r'^\+?[0-9 ]{8,20}$');
  static final RegExp _e164 = RegExp(r'^\+[1-9][0-9]{7,14}$');

  /// The digits of [phone] (spaces removed): 8–15 of them.
  static bool phoneOk(String phone) {
    final String p = phone.trim();
    if (!_digits.hasMatch(p)) {
      return false;
    }
    final int n = p.replaceAll(RegExp(r'[^0-9]'), '').length;
    return n >= 8 && n <= 15;
  }

  /// The first rule this identity breaks, or Right when it can be saved.
  Either<ValidationFailure, ClinicIdentity> validate() {
    final String n = name.trim();
    if (n.length < 2 || n.length > 60) {
      return const Left<ValidationFailure, ClinicIdentity>(
        ValidationFailure(field: 'name', messageKey: 'setup.identity.err_name'),
      );
    }
    if (nameEn.trim().length > 60) {
      return const Left<ValidationFailure, ClinicIdentity>(
        ValidationFailure(field: 'name_en', messageKey: 'setup.identity.err_name_en'),
      );
    }
    if (!phoneOk(phone)) {
      return const Left<ValidationFailure, ClinicIdentity>(
        ValidationFailure(field: 'phone', messageKey: 'setup.identity.err_phone'),
      );
    }
    if (address.trim().length > 200) {
      return const Left<ValidationFailure, ClinicIdentity>(
        ValidationFailure(field: 'address', messageKey: 'setup.identity.err_address'),
      );
    }
    final String w = whatsapp.replaceAll(' ', '');
    if (w.isNotEmpty && !_e164.hasMatch(w)) {
      return const Left<ValidationFailure, ClinicIdentity>(
        ValidationFailure(field: 'whatsapp', messageKey: 'setup.identity.err_whatsapp'),
      );
    }
    return Right<ValidationFailure, ClinicIdentity>(this);
  }

  /// The `set_clinic_rules` patch for this identity. [addressLang] is the language the address was
  /// typed in (the brand keeps it per language).
  Map<String, dynamic> toPatch({required String addressLang}) => <String, dynamic>{
    'name': name.trim(),
    'brand': <String, dynamic>{
      'phone': phone.trim(),
      'name_en': nameEn.trim().isEmpty ? null : nameEn.trim(),
      'address': <String, String>{addressLang: address.trim()},
    },
    'patient_whatsapp': whatsapp.replaceAll(' ', '').isEmpty ? null : whatsapp.replaceAll(' ', ''),
  };

  @override
  List<Object?> get props => <Object?>[name, nameEn, phone, address, whatsapp];
}
