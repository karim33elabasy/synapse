import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/vendors/domain/vendor_entities.dart';
import 'package:synapse/features/vendors/domain/vendors_repo.dart';

class WatchVendorsUsecase extends StreamUsecase<List<Vendor>, NoParams> {
  const WatchVendorsUsecase({required this.repo});

  final VendorsRepo repo;

  @override
  Stream<Either<Failure, List<Vendor>>> call({required NoParams params}) => repo.watchVendors();
}

/// Vendor id → what they billed, what was paid and what was bought for cash.
class WatchVendorTotalsUsecase extends StreamUsecase<Map<String, VendorTotals>, NoParams> {
  const WatchVendorTotalsUsecase({required this.repo});

  final VendorsRepo repo;

  @override
  Stream<Either<Failure, Map<String, VendorTotals>>> call({required NoParams params}) =>
      repo.watchTotals();
}

/// Saves a vendor's card (new or changed). The name is required.
class SaveVendorUsecase extends MainUsecase<Unit, Vendor> {
  const SaveVendorUsecase({required this.repo});

  final VendorsRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required Vendor params}) {
    final String name = params.name.trim();
    if (name.isEmpty ||
        name.length > Vendor.maxName ||
        params.phone.trim().length > Vendor.maxPhone ||
        params.phone2.trim().length > Vendor.maxPhone ||
        params.address.trim().length > Vendor.maxAddress ||
        params.taxNo.trim().length > Vendor.maxTaxNo ||
        params.notes.trim().length > Vendor.maxNotes) {
      return Future<Either<Failure, Unit>>.value(
        const Left<Failure, Unit>(
          ValidationFailure(field: 'vendor', messageKey: 'vendors.err.card'),
        ),
      );
    }
    return repo.saveVendor(params);
  }
}

class WatchVendorBillsUsecase extends StreamUsecase<List<VendorBill>, String> {
  const WatchVendorBillsUsecase({required this.repo});

  final VendorsRepo repo;

  @override
  Stream<Either<Failure, List<VendorBill>>> call({required String params}) =>
      repo.watchBills(params);
}

class WatchVendorPaymentsUsecase extends StreamUsecase<List<VendorPayment>, String> {
  const WatchVendorPaymentsUsecase({required this.repo});

  final VendorsRepo repo;

  @override
  Stream<Either<Failure, List<VendorPayment>>> call({required String params}) =>
      repo.watchPayments(params);
}

/// Records a bill a vendor sent on account: an amount above zero, texts within their limits, and a due
/// day that is not before the bill's day.
class RecordVendorBillUsecase extends MainUsecase<String, RecordVendorBillParams> {
  const RecordVendorBillUsecase({required this.repo});

  final VendorsRepo repo;

  @override
  Future<Either<Failure, String>> call({required RecordVendorBillParams params}) {
    final VendorBillDraft d = params.draft;
    final DateTime? due = d.dueOn;
    final DateTime? on = d.billedOn;
    if (d.amountMinor <= 0 ||
        d.reference.trim().length > VendorBillDraft.maxReference ||
        d.note.trim().length > VendorBillDraft.maxNote ||
        (due != null && on != null && due.isBefore(DateTime(on.year, on.month, on.day)))) {
      return Future<Either<Failure, String>>.value(
        const Left<Failure, String>(
          ValidationFailure(field: 'bill', messageKey: 'vendors.err.bill'),
        ),
      );
    }
    return repo.recordBill(params);
  }
}

/// Reverses a bill; a reason is required and a reversal is never reversed.
class ReverseVendorBillUsecase extends MainUsecase<String, ReverseVendorBillParams> {
  const ReverseVendorBillUsecase({required this.repo});

  final VendorsRepo repo;

  @override
  Future<Either<Failure, String>> call({required ReverseVendorBillParams params}) {
    final String reason = params.reason.trim();
    if (reason.isEmpty || reason.length > 200) {
      return Future<Either<Failure, String>>.value(
        const Left<Failure, String>(
          ValidationFailure(field: 'reason', messageKey: 'expenses.err.reason'),
        ),
      );
    }
    if (params.bill.isReversal || params.bill.isReversed) {
      return Future<Either<Failure, String>>.value(
        const Left<Failure, String>(
          ValidationFailure(field: 'bill', messageKey: 'expenses.err.already_reversed'),
        ),
      );
    }
    return repo.reverseBill(params);
  }
}
