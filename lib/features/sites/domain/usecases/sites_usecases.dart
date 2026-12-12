import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/sites/domain/entities/site_growth.dart';
import 'package:synapse/features/sites/domain/entities/site_overview.dart';
import 'package:synapse/features/sites/domain/params/sites_params.dart';
import 'package:synapse/features/sites/domain/repo/sites_repo.dart';

/// Whether the working member holds [p]; the server checks again.
bool _can(CurrentMember? Function() member, Permission p) => member()?.can(p) ?? false;

Future<Either<Failure, T>> _guard<T>(
  CurrentMember? Function() member,
  Permission p,
  Future<Either<Failure, T>> Function() run,
) async {
  if (!_can(member, p)) {
    return Left<Failure, T>(const NotAllowedFailure());
  }
  return run();
}

/// Needs `sites.view`.
class LoadSiteUsecase extends MainUsecase<SiteOverview, NoParams> {
  const LoadSiteUsecase({required this.repo, required this.member});

  final SitesRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, SiteOverview>> call({required NoParams params}) =>
      _guard(member, Permission.sitesView, repo.load);
}

/// Needs `sites.edit`.
class CreateSiteUsecase extends MainUsecase<Unit, CreateSiteParams> {
  const CreateSiteUsecase({required this.repo, required this.member});

  final SitesRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, Unit>> call({required CreateSiteParams params}) =>
      _guard(member, Permission.sitesEdit, () => repo.create(params: params));
}

/// Needs `sites.edit`.
class SetSiteLanguagesUsecase extends MainUsecase<Unit, SetSiteLanguagesParams> {
  const SetSiteLanguagesUsecase({required this.repo, required this.member});

  final SitesRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, Unit>> call({required SetSiteLanguagesParams params}) =>
      _guard(member, Permission.sitesEdit, () => repo.setLanguages(params: params));
}

/// Needs `sites.edit`; [params] is the design's key and whether the pages it does not have are kept.
class ApplySiteTemplateUsecase extends MainUsecase<Unit, ({String template, bool keepExtra})> {
  const ApplySiteTemplateUsecase({required this.repo, required this.member});

  final SitesRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, Unit>> call({required ({String template, bool keepExtra}) params}) =>
      _guard(
        member,
        Permission.sitesEdit,
        () => repo.applyTemplate(template: params.template, keepExtra: params.keepExtra),
      );
}

/// Needs `sites.view`; [params] is the site's subdomain. Answers the address to open.
class PreviewSiteUsecase extends MainUsecase<String, String> {
  const PreviewSiteUsecase({required this.repo, required this.member});

  final SitesRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, String>> call({required String params}) =>
      _guard(member, Permission.sitesView, () => repo.preview(subdomain: params));
}

/// Needs `sites.publish`; [params] is the site's subdomain.
class PublishSiteUsecase extends MainUsecase<SitePublished, String> {
  const PublishSiteUsecase({required this.repo, required this.member});

  final SitesRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, SitePublished>> call({required String params}) =>
      _guard(member, Permission.sitesPublish, () => repo.publish(subdomain: params));
}

/// Needs `sites.edit`; [params] is the site's subdomain and, optionally, the slug of the page the editor opens on.
/// Answers the one-time address of the editor.
class OpenEditorSessionUsecase extends MainUsecase<Uri, ({String subdomain, String? page})> {
  const OpenEditorSessionUsecase({required this.repo, required this.member});

  final SitesRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, Uri>> call({required ({String subdomain, String? page}) params}) => _guard(
    member,
    Permission.sitesEdit,
    () => repo.editorSession(subdomain: params.subdomain, page: params.page),
  );
}

/// Needs `sites.publish`; [params] is the site's subdomain.
class UnpublishSiteUsecase extends MainUsecase<Unit, String> {
  const UnpublishSiteUsecase({required this.repo, required this.member});

  final SitesRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, Unit>> call({required String params}) =>
      _guard(member, Permission.sitesPublish, () => repo.unpublish(subdomain: params));
}

class RollbackSiteParams {
  const RollbackSiteParams({required this.subdomain, required this.number});

  final String subdomain;
  final int number;
}

/// Needs `sites.publish`.
class RollbackSiteUsecase extends MainUsecase<SitePublished, RollbackSiteParams> {
  const RollbackSiteUsecase({required this.repo, required this.member});

  final SitesRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, SitePublished>> call({required RollbackSiteParams params}) => _guard(
    member,
    Permission.sitesPublish,
    () => repo.rollback(subdomain: params.subdomain, number: params.number),
  );
}

/// Needs `sites.view`; [params] is the range of days.
class SiteReportParams {
  const SiteReportParams({required this.from, required this.to});

  final DateTime from;
  final DateTime to;
}

/// Needs `sites.view`. The server leaves the money out unless the member holds `reports.money_ads`.
class LoadSiteReportUsecase extends MainUsecase<SiteReport, SiteReportParams> {
  const LoadSiteReportUsecase({required this.repo, required this.member});

  final SitesRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, SiteReport>> call({required SiteReportParams params}) =>
      _guard(member, Permission.sitesView, () => repo.report(from: params.from, to: params.to));
}

/// Needs `sites.view`.
class LoadSiteQrUsecase extends MainUsecase<List<SiteQr>, NoParams> {
  const LoadSiteQrUsecase({required this.repo, required this.member});

  final SitesRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, List<SiteQr>>> call({required NoParams params}) =>
      _guard(member, Permission.sitesView, repo.qrList);
}

class SiteQrParams {
  const SiteQrParams({this.id, this.name, this.pageSlug, this.retired});

  final String? id;
  final String? name;
  final String? pageSlug;
  final bool? retired;
}

/// Needs `sites.edit`.
class CreateSiteQrUsecase extends MainUsecase<Unit, SiteQrParams> {
  const CreateSiteQrUsecase({required this.repo, required this.member});

  final SitesRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, Unit>> call({required SiteQrParams params}) => _guard(
    member,
    Permission.sitesEdit,
    () => repo.qrCreate(name: params.name ?? '', pageSlug: params.pageSlug ?? ''),
  );
}

/// Needs `sites.edit`.
class RenameSiteQrUsecase extends MainUsecase<Unit, SiteQrParams> {
  const RenameSiteQrUsecase({required this.repo, required this.member});

  final SitesRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, Unit>> call({required SiteQrParams params}) => _guard(
    member,
    Permission.sitesEdit,
    () => repo.qrRename(id: params.id ?? '', name: params.name ?? ''),
  );
}

/// Needs `sites.edit`.
class RetireSiteQrUsecase extends MainUsecase<Unit, SiteQrParams> {
  const RetireSiteQrUsecase({required this.repo, required this.member});

  final SitesRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, Unit>> call({required SiteQrParams params}) => _guard(
    member,
    Permission.sitesEdit,
    () => repo.qrRetire(id: params.id ?? '', retired: params.retired ?? true),
  );
}

/// Needs `sites.publish`; [params] is the landing page's slug. Answers version B's slug.
class CreateSiteVariantUsecase extends MainUsecase<String, String> {
  const CreateSiteVariantUsecase({required this.repo, required this.member});

  final SitesRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, String>> call({required String params}) =>
      _guard(member, Permission.sitesPublish, () => repo.variantCreate(page: params));
}

class PickSiteVariantParams {
  const PickSiteVariantParams({required this.page, required this.winner});

  final String page;

  /// 'a' or 'b'.
  final String winner;
}

/// Needs `sites.publish`.
class PickSiteVariantUsecase extends MainUsecase<Unit, PickSiteVariantParams> {
  const PickSiteVariantUsecase({required this.repo, required this.member});

  final SitesRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, Unit>> call({required PickSiteVariantParams params}) => _guard(
    member,
    Permission.sitesPublish,
    () => repo.variantPick(page: params.page, winner: params.winner),
  );
}

/// Needs `sites.view`.
class LoadSiteTrackingUsecase extends MainUsecase<SiteTracking, NoParams> {
  const LoadSiteTrackingUsecase({required this.repo, required this.member});

  final SitesRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, SiteTracking>> call({required NoParams params}) =>
      _guard(member, Permission.sitesView, repo.tracking);
}

/// Needs `sites.publish`; [params] is the pixel number, or null to remove it.
class SetSitePixelUsecase extends MainUsecase<SiteTracking, String?> {
  const SetSitePixelUsecase({required this.repo, required this.member});

  final SitesRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, SiteTracking>> call({required String? params}) =>
      _guard(member, Permission.sitesPublish, () => repo.pixelSet(pixel: params));
}

/// Needs `sites.view`: what is left of the editor's AI writing help.
class LoadSiteAiQuotaUsecase extends MainUsecase<SiteAiQuota, NoParams> {
  const LoadSiteAiQuotaUsecase({required this.repo, required this.member});

  final SitesRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, SiteAiQuota>> call({required NoParams params}) =>
      _guard(member, Permission.sitesView, repo.aiQuota);
}
