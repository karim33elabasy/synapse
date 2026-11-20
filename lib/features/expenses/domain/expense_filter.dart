import 'package:equatable/equatable.dart';

/// What the expenses list shows (specs/014 FR-025). Days are clinic days, `yyyy-MM-dd`, inclusive.
class ExpenseFilter extends Equatable {
  const ExpenseFilter({
    required this.fromDay,
    required this.toDay,
    this.branchId,
    this.categoryId,
    this.accountId,
    this.recordedBy,
    this.limit = 500,
  });

  final String fromDay;
  final String toDay;
  final String? branchId;
  final String? categoryId;
  final String? accountId;
  final String? recordedBy;
  final int limit;

  ExpenseFilter copyWith({
    String? fromDay,
    String? toDay,
    String? branchId,
    bool clearBranch = false,
    String? categoryId,
    bool clearCategory = false,
    String? accountId,
    bool clearAccount = false,
    String? recordedBy,
    bool clearRecordedBy = false,
  }) => ExpenseFilter(
    fromDay: fromDay ?? this.fromDay,
    toDay: toDay ?? this.toDay,
    branchId: clearBranch ? null : (branchId ?? this.branchId),
    categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
    accountId: clearAccount ? null : (accountId ?? this.accountId),
    recordedBy: clearRecordedBy ? null : (recordedBy ?? this.recordedBy),
    limit: limit,
  );

  static String day(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  List<Object?> get props => <Object?>[
    fromDay,
    toDay,
    branchId,
    categoryId,
    accountId,
    recordedBy,
    limit,
  ];
}
