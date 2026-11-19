import 'package:equatable/equatable.dart';

/// One non-drawer account's expenses on a day (specs/014 FR-015): shown beside the account totals.
class AccountExpenseTotal extends Equatable {
  const AccountExpenseTotal({
    required this.accountId,
    required this.kind,
    required this.name,
    required this.totalMinor,
  });

  final String accountId;

  /// `safe`, `bank`, `owner` or `wallet`.
  final String kind;
  final String name;

  /// Net of reversals, positive for money paid out.
  final int totalMinor;

  @override
  List<Object?> get props => <Object?>[accountId, kind, name, totalMinor];
}
