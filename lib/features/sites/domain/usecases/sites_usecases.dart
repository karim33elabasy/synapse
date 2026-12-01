import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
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

/// Needs `sites.edit`; [params] is the design's key.
class ApplySiteTemplateUsecase extends MainUsecase<Unit, String> {
  const ApplySiteTemplateUsecase({required this.repo, required this.member});

  final SitesRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, Unit>> call({required String params}) =>
      _guard(member, Permission.sitesEdit, () => repo.applyTemplate(template: params));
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

/// Needs `sites.edit`; [params] is the site's subdomain. Answers the one-time address of the editor.
class OpenEditorSessionUsecase extends MainUsecase<Uri, String> {
  const OpenEditorSessionUsecase({required this.repo, required this.member});

  final SitesRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, Uri>> call({required String params}) =>
      _guard(member, Permission.sitesEdit, () => repo.editorSession(subdomain: params));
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
