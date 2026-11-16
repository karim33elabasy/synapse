import 'package:equatable/equatable.dart';

/// The one banner the app shows for the licence (ui-contract §2). Pure data; text is made in the UI.
sealed class LicenceStrip extends Equatable {
  const LicenceStrip();

  @override
  List<Object?> get props => const <Object?>[];
}

/// Trial or Active, [days] left.
class EndingSoonStrip extends LicenceStrip {
  const EndingSoonStrip(this.days, {required this.isTrial});
  final int days;
  final bool isTrial;

  @override
  List<Object?> get props => <Object?>[days, isTrial];
}

/// Grace, until [until] (inclusive).
class InGraceStrip extends LicenceStrip {
  const InGraceStrip(this.until);
  final DateTime until;

  @override
  List<Object?> get props => <Object?>[until];
}

/// A suspension was recorded today and counts from tomorrow.
class PendingSuspensionStrip extends LicenceStrip {
  const PendingSuspensionStrip();
}

/// An expiry was recorded today and counts from tomorrow.
class PendingExpiryStrip extends LicenceStrip {
  const PendingExpiryStrip();
}

/// Expired since [endedOn].
class ExpiredStrip extends LicenceStrip {
  const ExpiredStrip(this.endedOn);
  final DateTime? endedOn;

  @override
  List<Object?> get props => <Object?>[endedOn];
}

class SuspendedStrip extends LicenceStrip {
  const SuspendedStrip();
}

/// Offline [days]; [left] days remain before read-only.
class OfflineWarnStrip extends LicenceStrip {
  const OfflineWarnStrip(this.days, this.left);
  final int days;
  final int left;

  @override
  List<Object?> get props => <Object?>[days, left];
}

class OfflineReadOnlyStrip extends LicenceStrip {
  const OfflineReadOnlyStrip(this.days);
  final int days;

  @override
  List<Object?> get props => <Object?>[days];
}

/// The PC date looks wrong. Never locks anything.
class ClockWrongStrip extends LicenceStrip {
  const ClockWrongStrip();
}

class NoStrip extends LicenceStrip {
  const NoStrip();
}
