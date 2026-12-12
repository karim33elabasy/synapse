import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/sites_strings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/sites/domain/editor_bridge.dart';
import 'package:synapse/features/sites/domain/entities/site_overview.dart';
import 'package:synapse/features/sites/domain/failures/sites_failures.dart';
import 'package:synapse/features/sites/domain/params/sites_params.dart';
import 'package:synapse/features/sites/domain/sites_config.dart';
import 'package:synapse/features/sites/domain/usecases/sites_usecases.dart';

/// What the screen is busy with (one thing at a time).
enum SitesBusy { load, create, languages, template, preview, publish, rollback, unpublish, editor }

class SitesState extends Equatable {
  const SitesState({
    this.loaded = false,
    this.overview,
    this.busy,
    this.failure,
    this.done,
    this.doneArgs = const <String>[],
    this.doneCount = 0,
    this.aiQuota,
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

  /// What is left of the editor's AI writing help; null until read (or when it cannot be).
  final SiteAiQuota? aiQuota;

  SitesState copyWith({
    bool? loaded,
    SiteOverview? overview,
    SitesBusy? Function()? busy,
    Failure? Function()? failure,
    String? done,
    List<String>? doneArgs,
    int? doneCount,
    SiteAiQuota? aiQuota,
  }) => SitesState(
    loaded: loaded ?? this.loaded,
    overview: overview ?? this.overview,
    busy: busy == null ? this.busy : busy(),
    failure: failure == null ? this.failure : failure(),
    done: done ?? this.done,
    doneArgs: doneArgs ?? this.doneArgs,
    doneCount: doneCount ?? this.doneCount,
    aiQuota: aiQuota ?? this.aiQuota,
  );

  @override
  List<Object?> get props => <Object?>[
    loaded,
    overview,
    busy,
    failure,
    done,
    doneArgs,
    doneCount,
    aiQuota,
  ];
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
    required this.editorUsecase,
    required this.open,
    required this.openEditor,
    this.aiQuotaUsecase,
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
  final OpenEditorSessionUsecase editorUsecase;

  /// Reads the AI allowance for the line on the screen; null leaves the line out.
  final LoadSiteAiQuotaUsecase? aiQuotaUsecase;

  /// Shows an address inside the app, in the web view page with its width presets (the system browser
  /// where the web view does not exist); [titleKey] is the translation key of its title; false when it could not be opened at all.
  final Future<bool> Function(Uri url, String titleKey) open;

  /// Shows the website editor inside the app until it is closed (the system browser where there is no web view).
  final EditorOpener openEditor;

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
    r.fold((Failure f) => _emit(state.copyWith(loaded: true, busy: () => null, failure: () => f)), (
      SiteOverview o,
    ) {
      _emit(state.copyWith(loaded: true, overview: o, busy: () => null, failure: () => null));
      if (o.site != null) {
        unawaited(_loadQuota());
      }
    });
  }

  /// The AI allowance, once the site is known; a refusal or no connection leaves the line out.
  Future<void> _loadQuota() async {
    final LoadSiteAiQuotaUsecase? use = aiQuotaUsecase;
    if (use == null) {
      return;
    }
    final Either<Failure, SiteAiQuota> r = await use(params: const NoParams());
    r.fold((Failure _) {}, (SiteAiQuota q) => _emit(state.copyWith(aiQuota: q)));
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

  /// Switches the design. The design the site already has changes nothing (the server agrees); [keepExtra] keeps the
  /// pages the new design does not have instead of setting them aside.
  Future<void> applyTemplate(String template, {bool keepExtra = true}) {
    if (template == state.overview?.site?.templateKey) {
      _emit(state.copyWith(done: SitesStrings.switchSame, doneCount: state.doneCount + 1));
      return Future<void>.value();
    }
    return _act<Unit>(
      SitesBusy.template,
      () => templateUsecase(params: (template: template, keepExtra: keepExtra)),
      (_) => _done(SitesStrings.switched),
    );
  }

  String? get _subdomain => state.overview?.site?.subdomain;

  /// Asks the Worker for a preview and shows it in the app.
  Future<void> preview() {
    final String? sub = _subdomain;
    if (sub == null) {
      return Future<void>.value();
    }
    return _act<String>(SitesBusy.preview, () => previewUsecase(params: sub), (String url) async {
      final Uri? uri = Uri.tryParse(url);
      final bool opened = uri != null && await open(uri, SitesStrings.preview);
      if (!opened) {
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

  /// Opens the website editor (specs/024 US5): asks the Worker for a one-time link, then shows the editor until
  /// it is closed; the screen reads the site again after. Where the app has no web view the link opens in the
  /// browser and publishing stays here. [page] is the slug of the page it opens on (home when null).
  Future<void> edit({String? page}) {
    final String? sub = _subdomain;
    if (sub == null) {
      return Future<void>.value();
    }
    return _act<Uri>(SitesBusy.editor, () => editorUsecase(params: (subdomain: sub, page: page)), (
      Uri url,
    ) async {
      switch (await openEditor(url, sub, publishForEditor, rollbackForEditor)) {
        case EditorOpened.inApp:
          await _refresh();
        case EditorOpened.browser:
          await _done(SitesStrings.editorInBrowser);
        case EditorOpened.failed:
          _emit(
            state.copyWith(
              failure: () =>
                  const Failure(errorMessage: 'browser', messageKey: SitesStrings.browserFailed),
            ),
          );
      }
    });
  }

  /// "Publish" pressed inside the editor: the same publish as the screen's, answered to the editor.
  Future<EditorPublishAnswer> publishForEditor() async {
    final String? sub = _subdomain;
    if (sub == null) {
      return const EditorPublishAnswer.failed('needs_site');
    }
    final Either<Failure, SitePublished> r = await publishUsecase(params: sub);
    return r.fold(
      (Failure f) => EditorPublishAnswer.failed(_editorCode(f)),
      EditorPublishAnswer.done,
    );
  }

  /// "Roll back" pressed in the editor's version history (the editor page asked the member first): the same
  /// rollback as the screen's, answered to the editor.
  Future<EditorRollbackAnswer> rollbackForEditor(int number) async {
    final String? sub = _subdomain;
    if (sub == null) {
      return const EditorRollbackAnswer.failed('needs_site');
    }
    final Either<Failure, SitePublished> r = await rollbackUsecase(
      params: RollbackSiteParams(subdomain: sub, number: number),
    );
    return r.fold(
      (Failure f) => EditorRollbackAnswer.failed(_editorCode(f)),
      EditorRollbackAnswer.done,
    );
  }

  /// The short code the editor is told for a failure.
  static String _editorCode(Failure f) => switch (f) {
    SitesFailure() => f.code,
    NotAllowedFailure() => 'not_allowed',
    NeedsInternetFailure() => 'offline',
    _ => 'server_error',
  };

  /// Shows the live website in the app.
  Future<void> openSite() async {
    final String? sub = _subdomain;
    if (sub == null) {
      return;
    }
    final bool ok = await open(Uri.parse(SitesConfig.url(sub)), SitesStrings.openSite);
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
