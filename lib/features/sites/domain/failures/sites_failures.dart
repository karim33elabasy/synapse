import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/sites_strings.dart';

/// Field names a [ValidationFailure] of the Websites screen carries.
abstract final class SitesFields {
  static const String subdomain = 'subdomain';
}

/// A refusal of the website functions or of the Worker, in plain words; [code] is the short code.
class SitesFailure extends Failure {
  const SitesFailure({required this.code, required super.messageKey})
    : super(errorMessage: 'sites');

  factory SitesFailure.of(String code) => SitesFailure(code: code, messageKey: keyOf(code));

  final String code;

  static String keyOf(String code) => switch (code) {
    'site_exists' => SitesStrings.errSiteExists,
    'invalid_value' => SitesStrings.errInvalidValue,
    'needs_site' => SitesStrings.errNeedsSite,
    'not_found' => SitesStrings.errNotFound,
    'version_conflict' => SitesStrings.errVersionConflict,
    'invalid_site' => SitesStrings.errInvalidSite,
    'too_large' => SitesStrings.errTooLarge,
    'unauthorized' => SitesStrings.errSession,
    _ => SitesStrings.errServer,
  };

  /// The address field's refusals of `site_create` (`name_taken`, `name_reserved`, `name_invalid`).
  static ValidationFailure? addressOf(String code) => switch (code) {
    'name_taken' => const ValidationFailure(
      field: SitesFields.subdomain,
      messageKey: SitesStrings.errNameTaken,
    ),
    'name_reserved' => const ValidationFailure(
      field: SitesFields.subdomain,
      messageKey: SitesStrings.errNameReserved,
    ),
    'name_invalid' => const ValidationFailure(
      field: SitesFields.subdomain,
      messageKey: SitesStrings.errNameInvalid,
    ),
    _ => null,
  };

  @override
  List<Object?> get props => <Object?>[code, messageKey];
}
