/// What "Fill a test clinic" made.
class TestClinicResult {
  const TestClinicResult({
    required this.services,
    required this.doctors,
    required this.patients,
    required this.bookings,
    required this.tickets,
    this.invoices = 0,
  });

  final int services;
  final int doctors;
  final int patients;
  final int bookings;
  final int tickets;

  /// Invoices of the money data (visits, a void, a refund).
  final int invoices;
}
