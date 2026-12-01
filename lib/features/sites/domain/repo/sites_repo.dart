import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/sites/domain/entities/site_overview.dart';
import 'package:synapse/features/sites/domain/params/sites_params.dart';

/// Settings › Websites (specs/024). Online only: with no connection every call answers
/// `NeedsInternetFailure`, except [load], which falls back to the last list loaded on this PC.
abstract class SitesRepo {
  /// `site_get` and `site_templates_list`. When the server cannot be reached the last list loaded comes back
  /// with `asOf` set; with none yet, `NeedsInternetFailure`.
  Future<Either<Failure, SiteOverview>> load();

  /// `site_create`: the address and a design. Refusals of the address are `ValidationFailure`s of
  /// [SitesFields.subdomain].
  Future<Either<Failure, Unit>> create({required CreateSiteParams params});

  /// `site_set_languages`.
  Future<Either<Failure, Unit>> setLanguages({required SetSiteLanguagesParams params});

  /// `site_apply_template`: the drafts become the design's pages.
  Future<Either<Failure, Unit>> applyTemplate({required String template});

  /// `POST /_admin/preview`: the address to open in the browser.
  Future<Either<Failure, String>> preview({required String subdomain});

  /// `POST /_admin/publish`.
  Future<Either<Failure, SitePublished>> publish({required String subdomain});

  /// `POST /_admin/rollback`.
  Future<Either<Failure, SitePublished>> rollback({required String subdomain, required int number});

  /// `POST /_admin/unpublish`: the website goes offline (back to draft); its versions stay.
  Future<Either<Failure, Unit>> unpublish({required String subdomain});

  /// `POST /_admin/editor-session`: the one-time address (valid 2 minutes) that opens the website editor.
  Future<Either<Failure, Uri>> editorSession({required String subdomain});
}
