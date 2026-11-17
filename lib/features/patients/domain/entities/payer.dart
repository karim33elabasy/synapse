import 'package:equatable/equatable.dart';

enum PayerKind {
  insurance('insurance'),
  company('company'),
  syndicate('syndicate'),
  government('government');

  const PayerKind(this.value);

  final String value;

  static PayerKind? fromValue(String? value) {
    for (final PayerKind k in PayerKind.values) {
      if (k.value == value) {
        return k;
      }
    }
    return null;
  }
}

/// Someone other than the patient who pays: an insurer, a company, a syndicate, the state.
class Payer extends Equatable {
  const Payer({
    required this.id,
    required this.kind,
    required this.name,
    this.nameI18n = const <String, String>{},
    this.isActive = true,
  });

  final String id;
  final PayerKind kind;

  /// 1 to 80 characters.
  final String name;

  /// Optional `{ar, en}` names.
  final Map<String, String> nameI18n;
  final bool isActive;

  /// The name for a language code, falling back to [name].
  String nameFor(String languageCode) {
    final String? t = nameI18n[languageCode];
    return t == null || t.trim().isEmpty ? name : t;
  }

  @override
  List<Object?> get props => <Object?>[id, kind, name, nameI18n, isActive];
}
