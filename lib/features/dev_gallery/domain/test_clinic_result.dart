/// What "Fill a test clinic" made.
class TestClinicResult {
  const TestClinicResult({
    required this.services,
    required this.doctors,
    required this.patients,
    required this.bookings,
    required this.tickets,
    this.invoices = 0,
    this.visits = 0,
    this.payments = 0,
    this.diagnoses = 0,
    this.transfers = 0,
  });

  final int services;
  final int doctors;
  final int patients;
  final int bookings;
  final int tickets;

  /// Invoices of the money data (visits, a void, a refund).
  final int invoices;

  /// Visits recorded, spread over every doctor.
  final int visits;

  /// Money rows taken or given back: visit payments, a later collect, a deposit and refunds.
  final int payments;

  /// Diagnoses the visits can use (found or added).
  final int diagnoses;

  /// Cash moved out of the test day's drawer, counting the reversal.
  final int transfers;
}
