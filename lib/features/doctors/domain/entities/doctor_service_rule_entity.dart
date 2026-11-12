import 'package:equatable/equatable.dart';

/// Whether a doctor adds a service to, or removes it from, the offer of the specialty.
enum OfferRule {
  include('include'),
  exclude('exclude');

  const OfferRule(this.value);

  final String value;

  static OfferRule? fromValue(String? value) {
    for (final OfferRule r in OfferRule.values) {
      if (r.value == value) {
        return r;
      }
    }
    return null;
  }
}

class DoctorServiceRuleEntity extends Equatable {
  const DoctorServiceRuleEntity({required this.doctorId, required this.itemId, required this.rule});

  final String doctorId;
  final String itemId;
  final OfferRule rule;

  @override
  List<Object?> get props => <Object?>[doctorId, itemId, rule];
}
