import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/vendors/data/local_vendors_datasource.dart';
import 'package:synapse/features/vendors/domain/vendor_entities.dart';
import 'package:synapse/features/vendors/domain/vendors_repo.dart';
import 'package:uuid/uuid.dart';

class VendorsRepoImpl with RepoExecutor implements VendorsRepo {
  const VendorsRepoImpl({required this.local, required this.clock});

  final LocalVendorsDatasource local;
  final ClockService clock;

  static const Uuid _uuid = Uuid();

  static String _day(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  String _today() => _day(clock.now().toLocal());

  @override
  Stream<Either<Failure, List<Vendor>>> watchVendors() => executeStream(local.watchVendors);

  @override
  Stream<Either<Failure, Map<String, VendorTotals>>> watchTotals() =>
      executeStream(local.watchTotals);

  @override
  Future<Either<Failure, Unit>> saveVendor(Vendor vendor) => execute<Unit>(() async {
    await local.saveVendor(vendor);
    return unit;
  });

  @override
  Stream<Either<Failure, List<VendorBill>>> watchBills(String vendorId) =>
      executeStream(() => local.watchBills(vendorId));

  @override
  Stream<Either<Failure, List<VendorPayment>>> watchPayments(String vendorId) =>
      executeStream(() => local.watchPayments(vendorId));

  @override
  Future<Either<Failure, String>> recordBill(RecordVendorBillParams p) => execute<String>(() async {
    final VendorBillDraft d = p.draft;
    // A lab case keeps its patient and doctor beside the bill (the statement and reports name them).
    final String? line = d.invoiceLineId;
    final ({String? contactId, String? doctorId}) parties = line == null
        ? (contactId: null, doctorId: null)
        : await local.lineParties(line);
    return local.insertBill(
      id: p.id,
      vendorId: d.vendorId,
      branchId: p.branchId,
      amountMinor: d.amountMinor,
      currency: await local.currency(),
      billedOn: d.billedOn == null ? _today() : _day(d.billedOn!),
      dueOn: d.dueOn == null ? null : _day(d.dueOn!),
      reference: d.reference,
      note: d.note,
      categoryId: d.categoryId,
      doctorId: d.doctorId ?? parties.doctorId,
      contactId: parties.contactId,
      invoiceLineId: line,
      photoPath: p.photoPath,
      photoLocalPath: p.photoLocalPath,
    );
  });

  @override
  Future<Either<Failure, String>> reverseBill(ReverseVendorBillParams p) =>
      execute<String>(() async {
        final VendorBill b = p.bill;
        return local.insertBill(
          id: _uuid.v4(),
          vendorId: b.vendorId,
          branchId: b.branchId,
          amountMinor: -b.amountMinor,
          currency: await local.currency(),
          billedOn: _today(),
          reference: b.reference,
          categoryId: b.categoryId,
          doctorId: b.doctorId,
          contactId: b.contactId,
          reversesBillId: b.id,
          reason: p.reason,
        );
      });
}
