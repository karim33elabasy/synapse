import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/inbox_strings.dart';

/// Meta refused "Connect Facebook & Instagram"; [permission] is the one it named, when it did.
class MetaRefusedFailure extends Failure {
  const MetaRefusedFailure({this.permission})
    : super(errorMessage: 'meta_refused', messageKey: InboxStrings.metaRefusedOther);

  final String? permission;

  @override
  List<Object?> get props => <Object?>[errorMessage, permission];
}

/// The clinic has no stored Meta key yet (Settings › Ads connects it).
class MetaNeedsAdsFailure extends Failure {
  const MetaNeedsAdsFailure()
    : super(errorMessage: 'ads_not_connected', messageKey: InboxStrings.metaNeedsAds);
}

/// The server has no such action yet (`wa-send` answered 404): said in plain words, not as an error.
class NotAvailableYetFailure extends Failure {
  const NotAvailableYetFailure()
    : super(errorMessage: 'not_available_yet', messageKey: InboxStrings.settingsNotAvailable);
}
