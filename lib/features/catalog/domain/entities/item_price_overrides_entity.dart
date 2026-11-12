import 'package:equatable/equatable.dart';

/// The price overrides of one service: per branch and per doctor, in minor units (specs/003 T112).
class ItemPriceOverrides extends Equatable {
  const ItemPriceOverrides({
    this.branchMinor = const <String, int>{},
    this.doctorMinor = const <String, int>{},
  });

  static const ItemPriceOverrides none = ItemPriceOverrides();

  final Map<String, int> branchMinor;
  final Map<String, int> doctorMinor;

  @override
  List<Object?> get props => <Object?>[branchMinor, doctorMinor];
}
