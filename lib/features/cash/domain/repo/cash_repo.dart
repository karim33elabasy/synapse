import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/cash/domain/entities/cash_entities.dart';
import 'package:synapse/features/cash/domain/params/cash_params.dart';

abstract class CashRepo {
  Stream<Either<Failure, CashDayView?>> watchOpenDay();
  Stream<Either<Failure, List<CashDayView>>> watchDays({required bool allPcs});
  Stream<Either<Failure, List<CashDayView>>> watchOpenDays();
  Future<Either<Failure, CashDayView?>> loadDay(String dayId);
  Future<Either<Failure, ClosingReport>> closingReport(String dayId);
  Stream<Either<Failure, List<CashAccount>>> watchAccounts();
  Stream<Either<Failure, CashSettings>> watchSettings();
  Future<Either<Failure, CashSettings>> settings();
  Future<Either<Failure, int?>> previousClosing();
  Future<Either<Failure, String>> openDay(OpenDayParams params);
  Future<Either<Failure, String>> closeDay(CloseDayParams params);
  Future<Either<Failure, String>> transfer(TransferParams params);
  Future<Either<Failure, String>> reverseTransfer(ReverseTransferParams params);
  Future<Either<Failure, String>> saveAccount(SaveAccountParams params);

  /// Online only: today's non-cash money per account (specs/012 R9), largest first.
  Future<Either<Failure, List<AccountMoney>>> accountTotalsToday();
}
