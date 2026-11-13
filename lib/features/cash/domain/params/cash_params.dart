import 'package:equatable/equatable.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';

/// A member and what they ask for; the use case checks the permission first.
typedef CashActing<P> = ({CurrentMember? member, P params});

class OpenDayParams extends Equatable {
  const OpenDayParams({
    required this.businessDate,
    required this.countedMinor,
    this.countDetails = const <int, int>{},
    this.differenceReason,
  });

  final String businessDate;
  final int countedMinor;

  /// Notes and coins counted: denomination (minor units) to pieces. Optional.
  final Map<int, int> countDetails;
  final String? differenceReason;

  @override
  List<Object?> get props => <Object?>[businessDate, countedMinor, countDetails, differenceReason];
}

class CloseDayParams extends Equatable {
  const CloseDayParams({
    required this.dayId,
    required this.countedMinor,
    this.countDetails = const <int, int>{},
    this.differenceReason,
    this.methodChecks = const <String, bool>{},
  });

  final String dayId;
  final int countedMinor;
  final Map<int, int> countDetails;
  final String? differenceReason;

  /// Method id to "matches the machine or bank" tick, for the methods the clinic checks.
  final Map<String, bool> methodChecks;

  @override
  List<Object?> get props => <Object?>[
    dayId,
    countedMinor,
    countDetails,
    differenceReason,
    methodChecks,
  ];
}

class TransferParams extends Equatable {
  const TransferParams({
    required this.toAccountId,
    required this.amountMinor,
    this.note,
    this.confirmedOverExpected = false,
  });

  final String toAccountId;
  final int amountMinor;
  final String? note;

  /// The receptionist confirmed a transfer above the expected cash.
  final bool confirmedOverExpected;

  @override
  List<Object?> get props => <Object?>[toAccountId, amountMinor, note, confirmedOverExpected];
}

class ReverseTransferParams extends Equatable {
  const ReverseTransferParams({required this.transferId, required this.reason});

  final String transferId;
  final String reason;

  @override
  List<Object?> get props => <Object?>[transferId, reason];
}

class SaveAccountParams extends Equatable {
  const SaveAccountParams({
    this.id,
    required this.kind,
    required this.nameAr,
    required this.nameEn,
    this.isActive = true,
  });

  final String? id;

  /// `safe`, `bank`, `owner` or `wallet` (drawers are made by the PC itself).
  final String kind;
  final String nameAr;
  final String nameEn;
  final bool isActive;

  @override
  List<Object?> get props => <Object?>[id, kind, nameAr, nameEn, isActive];
}
