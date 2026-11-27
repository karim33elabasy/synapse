import 'package:synapse/features/catalog/domain/entities/service_entity.dart';

/// The doctor's time grid (phase 2 scheduling model, review A item 16): bookings start on steps of the
/// slot length from the period's start, and a service takes 1 to [maxSlots] slots in a row.
abstract final class SlotGrid {
  static const int maxSlots = 4;

  /// The slots one booking of [service] takes on a grid of [slotMinutes]: its own `slots`, else its
  /// length rounded up to whole slots (at most [maxSlots]); one slot when there is no service.
  static int slotsOf(ServiceEntity? service, int slotMinutes) {
    final int? own = service?.slots;
    if (own != null) {
      return own.clamp(1, maxSlots);
    }
    final int length = service?.durationMin ?? 0;
    if (length <= 0 || slotMinutes <= 0) {
      return 1;
    }
    return ((length + slotMinutes - 1) ~/ slotMinutes).clamp(1, maxSlots);
  }

  /// How long one booking of [service] lasts on a grid of [slotMinutes].
  static int minutesOf(ServiceEntity? service, int slotMinutes) =>
      slotsOf(service, slotMinutes) * (slotMinutes > 0 ? slotMinutes : 30);

  /// The estimated time of the [place]-th patient (1-based) of a period that starts at [periodStartMin]:
  /// one slot each («دورك تقريبًا 7:45»).
  static int estimateFor({
    required int periodStartMin,
    required int place,
    required int slotMinutes,
  }) => periodStartMin + (place < 1 ? 0 : place - 1) * (slotMinutes > 0 ? slotMinutes : 30);
}
