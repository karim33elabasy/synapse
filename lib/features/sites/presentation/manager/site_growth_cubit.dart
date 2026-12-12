import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/sites_strings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/sites/domain/entities/site_growth.dart';
import 'package:synapse/features/sites/domain/usecases/sites_usecases.dart';

/// The ranges of the report's quick buttons.
enum ReportRange { thisMonth, lastMonth, last90, custom }

/// What the growth tabs are busy with (one write at a time).
enum GrowthBusy { report, qr, tracking, write }

class SiteGrowthState extends Equatable {
  const SiteGrowthState({
    this.range = ReportRange.thisMonth,
    this.from,
    this.to,
    this.report,
    this.reportFailure,
    this.qr,
    this.qrAt,
    this.qrFailure,
    this.tracking,
    this.trackingFailure,
    this.busy,
    this.failure,
    this.done,
    this.doneArgs = const <String>[],
    this.doneCount = 0,
  });

  final ReportRange range;
  final DateTime? from;
  final DateTime? to;
  final SiteReport? report;
  final Failure? reportFailure;
  final List<SiteQr>? qr;

  /// When [qr] was read (the scan counts are as of then).
  final DateTime? qrAt;
  final Failure? qrFailure;
  final SiteTracking? tracking;
  final Failure? trackingFailure;
  final GrowthBusy? busy;

  /// Why the last write did not work.
  final Failure? failure;
  final String? done;
  final List<String> doneArgs;
  final int doneCount;

  SiteGrowthState copyWith({
    ReportRange? range,
    DateTime? from,
    DateTime? to,
    SiteReport? Function()? report,
    Failure? Function()? reportFailure,
    List<SiteQr>? Function()? qr,
    DateTime? qrAt,
    Failure? Function()? qrFailure,
    SiteTracking? Function()? tracking,
    Failure? Function()? trackingFailure,
    GrowthBusy? Function()? busy,
    Failure? Function()? failure,
    String? done,
    List<String>? doneArgs,
    int? doneCount,
  }) => SiteGrowthState(
    range: range ?? this.range,
    from: from ?? this.from,
    to: to ?? this.to,
    report: report == null ? this.report : report(),
    reportFailure: reportFailure == null ? this.reportFailure : reportFailure(),
    qr: qr == null ? this.qr : qr(),
    qrAt: qrAt ?? this.qrAt,
    qrFailure: qrFailure == null ? this.qrFailure : qrFailure(),
    tracking: tracking == null ? this.tracking : tracking(),
    trackingFailure: trackingFailure == null ? this.trackingFailure : trackingFailure(),
    busy: busy == null ? this.busy : busy(),
    failure: failure == null ? this.failure : failure(),
    done: done ?? this.done,
    doneArgs: doneArgs ?? this.doneArgs,
    doneCount: doneCount ?? this.doneCount,
  );

  @override
  List<Object?> get props => <Object?>[
    range,
    from,
    to,
    report,
    reportFailure,
    qr,
    qrAt,
    qrFailure,
    tracking,
    trackingFailure,
    busy,
    failure,
    done,
    doneArgs,
    doneCount,
  ];
}

/// The report, QR codes, A/B tests and the Meta pixel of Settings › Websites (specs/024 US6). Online only; the
/// server checks every key again. Reads are one call each, so a failing one leaves the others on screen.
class SiteGrowthCubit extends Cubit<SiteGrowthState> {
  SiteGrowthCubit({
    required this.member,
    required this.reportUsecase,
    required this.qrListUsecase,
    required this.qrCreateUsecase,
    required this.qrRenameUsecase,
    required this.qrRetireUsecase,
    required this.variantCreateUsecase,
    required this.variantPickUsecase,
    required this.trackingUsecase,
    required this.pixelUsecase,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now,
       super(const SiteGrowthState());

  final CurrentMember? member;
  final LoadSiteReportUsecase reportUsecase;
  final LoadSiteQrUsecase qrListUsecase;
  final CreateSiteQrUsecase qrCreateUsecase;
  final RenameSiteQrUsecase qrRenameUsecase;
  final RetireSiteQrUsecase qrRetireUsecase;
  final CreateSiteVariantUsecase variantCreateUsecase;
  final PickSiteVariantUsecase variantPickUsecase;
  final LoadSiteTrackingUsecase trackingUsecase;
  final SetSitePixelUsecase pixelUsecase;
  final DateTime Function() _now;

  /// The report may not span more than this many days (the server refuses more).
  static const int maxDays = 400;

  bool get canEdit => member?.can(Permission.sitesEdit) ?? false;
  bool get canPublish => member?.can(Permission.sitesPublish) ?? false;

  void _emit(SiteGrowthState s) {
    if (!isClosed) {
      emit(s);
    }
  }

  /// The days of a quick range, ending today (the clinic's day as this PC sees it).
  static (DateTime, DateTime) daysOf(ReportRange r, DateTime now) {
    final DateTime today = DateTime(now.year, now.month, now.day);
    return switch (r) {
      ReportRange.thisMonth || ReportRange.custom => (DateTime(now.year, now.month), today),
      ReportRange.lastMonth => (
        DateTime(now.year, now.month - 1),
        DateTime(now.year, now.month, 0),
      ),
      ReportRange.last90 => (today.subtract(const Duration(days: 89)), today),
    };
  }

  /// Whether [from] … [to] is a range the server accepts.
  static bool validRange(DateTime from, DateTime to) =>
      !to.isBefore(from) && to.difference(from).inDays < maxDays;

  Future<void> start() async {
    final (DateTime, DateTime) d = daysOf(ReportRange.thisMonth, _now());
    _emit(state.copyWith(from: d.$1, to: d.$2));
    await Future.wait(<Future<void>>[loadReport(), loadQr(), loadTracking()]);
  }

  Future<void> pickRange(ReportRange r) async {
    if (r == ReportRange.custom) {
      _emit(state.copyWith(range: r));
      return;
    }
    final (DateTime, DateTime) d = daysOf(r, _now());
    _emit(state.copyWith(range: r, from: d.$1, to: d.$2));
    await loadReport();
  }

  /// "Show" of the custom dates.
  Future<void> showCustom(DateTime from, DateTime to) async {
    if (!validRange(from, to)) {
      return;
    }
    _emit(state.copyWith(range: ReportRange.custom, from: from, to: to));
    await loadReport();
  }

  Future<void> loadReport() async {
    final DateTime? from = state.from;
    final DateTime? to = state.to;
    if (from == null || to == null) {
      return;
    }
    _emit(state.copyWith(busy: () => GrowthBusy.report, reportFailure: () => null));
    final Either<Failure, SiteReport> r = await reportUsecase(
      params: SiteReportParams(from: from, to: to),
    );
    r.fold(
      (Failure f) => _emit(state.copyWith(busy: () => null, reportFailure: () => f)),
      (SiteReport v) => _emit(state.copyWith(busy: () => null, report: () => v)),
    );
  }

  Future<void> loadQr() async {
    _emit(state.copyWith(qrFailure: () => null));
    final Either<Failure, List<SiteQr>> r = await qrListUsecase(params: const NoParams());
    r.fold(
      (Failure f) => _emit(state.copyWith(qrFailure: () => f)),
      (List<SiteQr> v) => _emit(state.copyWith(qr: () => v, qrAt: _now())),
    );
  }

  Future<void> loadTracking() async {
    _emit(state.copyWith(trackingFailure: () => null));
    final Either<Failure, SiteTracking> r = await trackingUsecase(params: const NoParams());
    r.fold(
      (Failure f) => _emit(state.copyWith(trackingFailure: () => f)),
      (SiteTracking v) => _emit(state.copyWith(tracking: () => v)),
    );
  }

  /// One write: busy while it runs, its refusal in [SiteGrowthState.failure], [onDone] when it worked.
  Future<bool> _write<T>(
    Future<Either<Failure, T>> Function() run,
    Future<void> Function(T value) onDone,
  ) async {
    if (state.busy == GrowthBusy.write) {
      return false;
    }
    _emit(state.copyWith(busy: () => GrowthBusy.write, failure: () => null));
    final Either<Failure, T> r = await run();
    return r.fold(
      (Failure f) async {
        _emit(state.copyWith(busy: () => null, failure: () => f));
        return false;
      },
      (T v) async {
        await onDone(v);
        _emit(state.copyWith(busy: () => null));
        return true;
      },
    );
  }

  void _done(String key, [List<String> args = const <String>[]]) =>
      _emit(state.copyWith(done: key, doneArgs: args, doneCount: state.doneCount + 1));

  Future<bool> createQr({required String name, required String pageSlug}) => _write<Unit>(
    () => qrCreateUsecase(
      params: SiteQrParams(name: name.trim(), pageSlug: pageSlug),
    ),
    (_) async {
      _done(SitesStrings.qrCreated);
      await loadQr();
    },
  );

  Future<bool> renameQr(SiteQr q, String name) => _write<Unit>(
    () => qrRenameUsecase(
      params: SiteQrParams(id: q.id, name: name.trim()),
    ),
    (_) async {
      _done(SitesStrings.qrRenamed);
      await loadQr();
    },
  );

  Future<bool> retireQr(SiteQr q, {required bool retired}) => _write<Unit>(
    () => qrRetireUsecase(
      params: SiteQrParams(id: q.id, retired: retired),
    ),
    (_) async {
      _done(retired ? SitesStrings.qrRetired : SitesStrings.qrRestored);
      await loadQr();
    },
  );

  /// Makes version B of a landing page; answers its slug, or null when it was refused.
  Future<String?> tryVariant(String page) async {
    String? slug;
    final bool ok = await _write<String>(() => variantCreateUsecase(params: page), (
      String s,
    ) async {
      slug = s;
      _done(SitesStrings.abTried, <String>[s]);
      await loadReport();
    });
    return ok ? slug : null;
  }

  /// Keeps [winner] ('a' or 'b'); true when it was saved.
  Future<bool> pickVariant(String page, String winner) => _write<Unit>(
    () => variantPickUsecase(
      params: PickSiteVariantParams(page: page, winner: winner),
    ),
    (_) async {
      _done(SitesStrings.abPickedToast);
      await loadReport();
    },
  );

  /// The digits as typed, spaces dropped; null when empty.
  static String? cleanPixel(String raw) {
    final String t = raw.replaceAll(RegExp(r'\s'), '');
    return t.isEmpty ? null : t;
  }

  /// Whether [raw] is empty (removes the number) or 5 to 20 digits.
  static bool validPixel(String raw) {
    final String? p = cleanPixel(raw);
    return p == null || RegExp(r'^\d{5,20}$').hasMatch(p);
  }

  Future<bool> savePixel(String raw) {
    final String? p = cleanPixel(raw);
    return _write<SiteTracking>(() => pixelUsecase(params: p), (SiteTracking t) async {
      _emit(state.copyWith(tracking: () => t));
      _done(p == null ? SitesStrings.pxCleared : SitesStrings.pxSaved);
    });
  }

  void clearFailure() => _emit(state.copyWith(failure: () => null));
}
