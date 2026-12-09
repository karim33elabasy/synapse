import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/vendors/domain/vendor_entities.dart';

/// One bill on account to record.
class RecordVendorBillParams {
  const RecordVendorBillParams({
    required this.id,
    required this.draft,
    required this.branchId,
    this.photoPath,
    this.photoLocalPath,
  });

  final String id;
  final VendorBillDraft draft;
  final String branchId;

  /// `<org>/expenses/vb-<id>.<ext>` when a picture or PDF goes with it (uploaded later).
  final String? photoPath;
  final String? photoLocalPath;
}

/// Reverses one bill with a reason (a negative row on today's date).
class ReverseVendorBillParams {
  const ReverseVendorBillParams({required this.bill, required this.reason});

  final VendorBill bill;
  final String reason;
}

abstract class VendorsRepo {
  Stream<Either<Failure, List<Vendor>>> watchVendors();

  Stream<Either<Failure, Map<String, VendorTotals>>> watchTotals();

  Future<Either<Failure, Unit>> saveVendor(Vendor vendor);

  Stream<Either<Failure, List<VendorBill>>> watchBills(String vendorId);

  Stream<Either<Failure, List<VendorPayment>>> watchPayments(String vendorId);

  Future<Either<Failure, String>> recordBill(RecordVendorBillParams params);

  Future<Either<Failure, String>> reverseBill(ReverseVendorBillParams params);
}
