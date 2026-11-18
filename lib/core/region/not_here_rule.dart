/// "Not here ✗": a called patient who does not come goes back in the line after this many patients
/// (`organizations.settings.not_here_after`, written by `set_clinic_rules`; clinic-wide). Egyptian
/// clinics usually let two patients go in, then call the missing one again.
abstract class NotHereRule {
  static const int recommended = 2;
  static const int max = 10;

  /// The choices offered in Settings.
  static const List<int> choices = <int>[1, 2, 3, 4, 5];

  static int of(Object? v) => v is num && v >= 1 && v <= max ? v.toInt() : recommended;
}
