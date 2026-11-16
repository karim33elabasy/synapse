/// Column names of `subscriptions` (download only; notes and created_by never reach the PC).
abstract class SubscriptionsCols {
  static const String plan = 'plan';
  static const String period = 'period';
  static const String status = 'status';
  static const String startsOn = 'starts_on';
  static const String endsOn = 'ends_on';
  static const String amountMinor = 'amount_minor';
  static const String currency = 'currency';
  static const String createdAt = 'created_at';
}
