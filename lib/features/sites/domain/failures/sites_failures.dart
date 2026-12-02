import 'package:equatable/equatable.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/sites_strings.dart';

/// Field names a [ValidationFailure] of the Websites screen carries.
abstract final class SitesFields {
  static const String subdomain = 'subdomain';
}

/// One thing the Worker found wrong in the website (`errors[]` of an `invalid_site` answer): where it
/// is (`pages[1].draft.sections[0].content.title.ar`, `site.theme.font`) and why (`too_long`, `bad_value`).
class SiteProblem extends Equatable {
  const SiteProblem({required this.path, required this.code});

  final String path;
  final String code;

  @override
  List<Object?> get props => <Object?>[path, code];
}

/// One testimonial or before / after pair the website holds without a recorded consent (`items[]` of a
/// `consent_missing` answer): the page, the section, its [type] (`testimonials`, `before_after`) and which item.
/// Page, section and item are as the Worker names them: a slug or a position (counted from 0).
class ConsentGap extends Equatable {
  const ConsentGap({
    required this.type,
    this.page,
    this.section,
    this.item,
    this.code = 'consent_missing',
  });

  final String? page;
  final String? section;
  final String type;
  final String? item;
  final String code;

  @override
  List<Object?> get props => <Object?>[page, section, type, item, code];
}

/// A refusal of the website functions or of the Worker, in plain words; [code] is the short code.
/// The Worker may add [errors] (what is wrong and where) and a [detail] sentence; both are shown under
/// the message.
class SitesFailure extends Failure {
  const SitesFailure({
    required this.code,
    required super.messageKey,
    this.errors = const <SiteProblem>[],
    this.detail,
    this.consent = const <ConsentGap>[],
  }) : super(errorMessage: 'sites');

  factory SitesFailure.of(
    String code, {
    List<SiteProblem> errors = const <SiteProblem>[],
    String? detail,
    List<ConsentGap> consent = const <ConsentGap>[],
  }) => SitesFailure(
    code: code,
    messageKey: keyOf(code),
    errors: errors,
    detail: detail,
    consent: consent,
  );

  final String code;
  final List<SiteProblem> errors;
  final String? detail;

  /// What lacks a recorded consent (`consent_missing`, publish only).
  final List<ConsentGap> consent;

  static String keyOf(String code) => switch (code) {
    'site_exists' => SitesStrings.errSiteExists,
    'invalid_value' => SitesStrings.errInvalidValue,
    'needs_site' => SitesStrings.errNeedsSite,
    'not_found' || 'page_not_found' => SitesStrings.errNotFound,
    'version_conflict' => SitesStrings.errVersionConflict,
    'invalid_site' => SitesStrings.errInvalidSite,
    'too_large' => SitesStrings.errTooLarge,
    'unauthorized' => SitesStrings.errSession,
    'limited' => SitesStrings.errLimited,
    'variant_exists' => SitesStrings.errVariantExists,
    'consent_missing' => SitesStrings.errConsentMissing,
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
  List<Object?> get props => <Object?>[code, messageKey, errors, detail, consent];
}
