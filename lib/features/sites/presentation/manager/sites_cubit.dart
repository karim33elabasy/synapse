import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/sites_strings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/sites/domain/entities/site_overview.dart';
import 'package:synapse/features/sites/domain/failures/sites_failures.dart';
import 'package:synapse/features/sites/domain/params/sites_params.dart';
import 'package:synapse/features/sites/domain/sites_config.dart';
import 'package:synapse/features/sites/domain/usecases/sites_usecases.dart';

/// What the screen is busy with (one thing at a time).
enum SitesBusy { load, create, languages, template, preview, publish, rollback, unpublish }

class SitesState extends Equatable {
  const SitesState({
    this.loaded = false,
    this.overview,
    this.busy,
    this.failure,
    this.done,
    this.doneArgs = const <String>[],
    this.doneCount = 0,
  });

  /// The first load has ended (with [overview] or with [failure]).
  final bool loaded;
  final SiteOverview? overview;
  final SitesBusy? busy;

  /// Why the last action or load did not work.
  final Failure? failure;

  /// The message key of the last action that worked; [doneCount] changes with each one.
  final String? done;
  final List<String> doneArgs;
  final int doneCount;

  SitesState copyWith({
    bool? loaded,
    SiteOverview? overview,
    SitesBusy? Function()? busy,
    Failure? Function()? failure,
    String? done,
    List<String>? doneArgs,
    int? doneCount,
  }) => SitesState(
    loaded: loaded ?? this.loaded,
    overview: overview ?? this.overview,
    busy: busy == null ? this.busy : busy(),
    failure: failure == null ? this.failure : failure(),
    done: done ?? this.done,
    doneArgs: doneArgs ?? this.doneArgs,
    doneCount: doneCount ?? this.doneCount,
  );

  @override
  List<Object?> get props => <Object?>[loaded, overview, busy, failure, done, doneArgs, doneCount];
}

/// Settings › Websites (specs/024 T020, T032): the address and design, languages, Preview, Publish, versions
/// and numbers. Online only; the server checks every key again.
class SitesCubit extends Cubit<SitesState> {
  SitesCubit({
    required this.member,
    required this.loadUsecase,
    required this.createUsecase,
    required this.languagesUsecase,
    required this.templateUsecase,
    required this.previewUsecase,
    required this.publishUsecase,
    required this.rollbackUsecase,
    required this.unpublishUsecase,
    required this.open,
  }) : super(const SitesState());

  final CurrentMember? member;
  final LoadSiteUsecase loadUsecase;
  final CreateSiteUsecase createUsecase;
  final SetSiteLanguagesUsecase languagesUsecase;
  final ApplySiteTemplateUsecase templateUsecase;
  final PreviewSiteUsecase previewUsecase;
  final PublishSiteUsecase publishUsecase;
  final RollbackSiteUsecase rollbackUsecase;
  final UnpublishSiteUsecase unpublishUsecase;

  /// Opens an address in the browser (`url_launcher`); false when it could not.
  final Future<bool> Function(Uri url) open;

  bool get canEdit => member?.can(Permission.sitesEdit) ?? false;
  bool get canPublish => member?.can(Permission.sitesPublish) ?? false;

  void _emit(SitesState s) {
    if (!isClosed) {
      emit(s);
    }
  }

  Future<void> start() async {
    _emit(state.copyWith(busy: () => SitesBusy.load, failure: () => null));
    final Either<Failure, SiteOverview> r = await loadUsecase(params: const NoParams());
    r.fold(
      (Failure f) => _emit(state.copyWith(loaded: true, busy: () => null, failure: () => f)),
      (SiteOverview o) =>
          _emit(state.copyWith(loaded: true, overview: o, busy: () => null, failure: () => null)),
    );
  }

  Future<void> _act<T>(
    SitesBusy busy,
    Future<Either<Failure, T>> Function() run,
    Future<void> Function(T value) onDone,
  ) async {
    if (state.busy != null) {
      return;
    }
    _emit(state.copyWith(busy: () => busy, failure: () => null));
    final Either<Failure, T> r = await run();
    await r.fold((Failure f) async => _emit(state.copyWith(busy: () => null, failure: () => f)), (
      T v,
    ) async {
      await onDone(v);
      _emit(state.copyWith(busy: () => null));
    });
  }

  Future<void> _done(String key, [List<String> args = const <String>[]]) async {
    _emit(state.copyWith(done: key, doneArgs: args, doneCount: state.doneCount + 1));
    await _refresh();
  }

  /// Reads the site again after a change; the last list stays when the PC cannot reach the server.
  Future<void> _refresh() async {
    final Either<Failure, SiteOverview> r = await loadUsecase(params: const NoParams());
    r.fold((Failure _) {}, (SiteOverview o) => _emit(state.copyWith(overview: o)));
  }

  /// The address as typed: trimmed and lower-cased.
  static String cleanAddress(String raw) => raw.trim().toLowerCase();

  /// The refusal of an address typed here, before the server is asked; null when it is fine.
  static ValidationFailure? checkAddress(String raw) =>
      SitesConfig.validSubdomain(cleanAddress(raw))
      ? null
      : const ValidationFailure(
          field: SitesFields.subdomain,
          messageKey: SitesStrings.errNameInvalid,
        );

  Future<void> create({required String address, required String? template}) async {
    final ValidationFailure? bad = checkAddress(address);
    if (bad != null || template == null) {
      _emit(state.copyWith(failure: () => bad ?? SitesFailure.of('not_found')));
      return;
    }
    await _act<Unit>(
      SitesBusy.create,
      () => createUsecase(
        params: CreateSiteParams(subdomain: cleanAddress(address), template: template),
      ),
      (_) => _done(SitesStrings.created),
    );
  }

  Future<void> setLanguages(String defaultLang, List<String> extra) => _act<Unit>(
    SitesBusy.languages,
    () => languagesUsecase(
      params: SetSiteLanguagesParams(defaultLang: defaultLang, extra: extra),
    ),
    (_) => _done(SitesStrings.langSaved),
  );

  Future<void> applyTemplate(String template) => _act<Unit>(
    SitesBusy.template,
    () => templateUsecase(params: template),
    (_) => _done(SitesStrings.switched),
  );

  String? get _subdomain => state.overview?.site?.subdomain;

  /// Asks the Worker for a preview and opens it in the browser.
  Future<void> preview() {
    final String? sub = _subdomain;
    if (sub == null) {
      return Future<void>.value();
    }
    return _act<String>(SitesBusy.preview, () => previewUsecase(params: sub), (String url) async {
      final Uri? uri = Uri.tryParse(url);
      final bool opened = uri != null && await open(uri);
      if (opened) {
        _emit(
          state.copyWith(
            done: SitesStrings.previewOpened,
            doneArgs: const <String>[],
            doneCount: state.doneCount + 1,
          ),
        );
      } else {
        _emit(
          state.copyWith(
            failure: () =>
                const Failure(errorMessage: 'browser', messageKey: SitesStrings.browserFailed),
          ),
        );
      }
    });
  }

  Future<void> publish() {
    final String? sub = _subdomain;
    if (sub == null) {
      return Future<void>.value();
    }
    return _act<SitePublished>(
      SitesBusy.publish,
      () => publishUsecase(params: sub),
      (SitePublished p) => _done(SitesStrings.published, <String>['${p.number}']),
    );
  }

  Future<void> rollback(int number) {
    final String? sub = _subdomain;
    if (sub == null) {
      return Future<void>.value();
    }
    return _act<SitePublished>(
      SitesBusy.rollback,
      () => rollbackUsecase(
        params: RollbackSiteParams(subdomain: sub, number: number),
      ),
      (SitePublished p) => _done(SitesStrings.rolledBack, <String>['${p.number}']),
    );
  }

  /// Takes the website offline (the screen asks first); the versions stay.
  Future<void> unpublish() {
    final String? sub = _subdomain;
    if (sub == null) {
      return Future<void>.value();
    }
    return _act<Unit>(
      SitesBusy.unpublish,
      () => unpublishUsecase(params: sub),
      (_) => _done(SitesStrings.unpublished),
    );
  }

  /// Opens the live website in the browser.
  Future<void> openSite() async {
    final String? sub = _subdomain;
    if (sub == null) {
      return;
    }
    final bool ok = await open(Uri.parse(SitesConfig.url(sub)));
    if (!ok) {
      _emit(
        state.copyWith(
          failure: () =>
              const Failure(errorMessage: 'browser', messageKey: SitesStrings.browserFailed),
        ),
      );
    }
  }

  void clearFailure() => _emit(state.copyWith(failure: () => null));
}
