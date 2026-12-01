/// The one rule for a website request that holds a place (status `requested`, specs/024 FR-034a), as SQL
/// fragments for the local queries; the server reads the same rule from `_appt_takes_place` / `_appt_is_booking`.
///
/// - A request whose `hold_counts` is `capacity` (the default) takes a real place: free times, capacity,
///   conflicts and the period maximum count it. `online_share` holds count only against the online share (the
///   server's online booking) and `outside` holds against nothing, so neither takes a place here.
/// - It is never a booking: not called, queued, reminded, nor counted in attendance, no-shows, follow-ups,
///   growth or reports, and it cannot arrive until confirmed. A request that was declined or expired (cancelled
///   with `request_declined` / `request_expired`) was never a booking either.
///
/// The `const` fields are for unprefixed columns and the usual `a.` alias; the functions take any prefix.
abstract final class ApptStates {
  /// The status value of a website request.
  static const String requested = 'requested';

  /// The cancel reasons of a request that never became a booking.
  static const String declined = 'request_declined';
  static const String expired = 'request_expired';

  /// The row takes a place (capacity, free times, conflicts, period maximum).
  static const String takesPlaceBare =
      "(status NOT IN ('cancelled', 'no_show') "
      "AND (status <> '$requested' OR COALESCE(hold_counts, 'capacity') = 'capacity'))";
  static const String takesPlaceA =
      "(a.status NOT IN ('cancelled', 'no_show') "
      "AND (a.status <> '$requested' OR COALESCE(a.hold_counts, 'capacity') = 'capacity'))";
  static String takesPlace(String p) =>
      "(${p}status NOT IN ('cancelled', 'no_show') "
      "AND (${p}status <> '$requested' OR COALESCE(${p}hold_counts, 'capacity') = 'capacity'))";

  /// The row is or was a booking: not a waiting request, nor a request that was declined or expired.
  static const String isBookingBare =
      "(status <> '$requested' AND COALESCE(cancel_reason_code, '') NOT IN ('$declined', '$expired'))";
  static const String isBookingA =
      "(a.status <> '$requested' AND COALESCE(a.cancel_reason_code, '') NOT IN ('$declined', '$expired'))";
  static const String isBookingAp =
      "(ap.status <> '$requested' AND COALESCE(ap.cancel_reason_code, '') NOT IN ('$declined', '$expired'))";
  static String isBooking(String p) =>
      "(${p}status <> '$requested' "
      "AND COALESCE(${p}cancel_reason_code, '') NOT IN ('$declined', '$expired'))";

  /// The statuses that are not a live booking: cancelled, no-show and a waiting request (SQL list body).
  static const String notLive = "'cancelled', 'no_show', '$requested'";
}
