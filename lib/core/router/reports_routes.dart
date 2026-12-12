import 'dart:typed_data';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/manager/session_bloc.dart';
import 'package:synapse/core/documents/document_printer.dart';
import 'package:synapse/core/documents/logo_cache.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/region/clinic_rules_watcher.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/licence_strings.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/cash/presentation/open_day_from_report.dart';
import 'package:synapse/features/instalments/presentation/instalments_factory.dart';
import 'package:synapse/features/reports/domain/report_catalogue.dart';
import 'package:synapse/features/reports/domain/report_spec.dart';
import 'package:synapse/features/reports/presentation/manager/report_cubit.dart';
import 'package:synapse/features/reports/presentation/manager/reports_home_cubit.dart';
import 'package:synapse/features/reports/presentation/report_page.dart';
import 'package:synapse/features/reports/presentation/reports_screen.dart';
import 'package:synapse/features/reports/presentation/widgets/report_export_menu.dart';
import 'package:synapse/features/shell/presentation/not_found_screen.dart';

/// The route builders of the Reports tab (specs/015 T053–T054), kept out of the main router so
/// slice 015's two tabs do not edit the same lines.
abstract class ReportsRoutes {
  /// The owner, and members with `reports.view`.
  static bool canSee(CurrentMember? m) => m != null && m.can(Permission.reportsView);

  /// `/reports`: today's summary and the list.
  static Widget home(
    BuildContext context, {
    required DateTime today,
    bool adToCash = false,
    bool growth = false,
    bool weekly = false,
  }) {
    final ClinicRules rules = getIt<ClinicRulesWatcher>().current;
    return BlocProvider<ReportsHomeCubit>(
      create: (_) => ReportsHomeCubit(
        day: ReportPeriod.day(today),
        watchSummary: getIt(),
        loadOptions: getIt(),
      )..start(),
      child: ReportsScreen(
        currency: rules.currency,
        onOpen: (String id, {String? day, String? branchId}) =>
            context.go(AppRoutes.reportOf(id, day: day, branchId: branchId)),
        // Listed only for reports.money_ads (specs/018 FR-024).
        onOpenAdToCash: adToCash ? () => context.go(AppRoutes.adToCash) : null,
        // The Growth section (specs/019), listed first for the members its routes let in.
        onOpenGrowth: growth ? () => context.go(AppRoutes.growth) : null,
        onOpenFunnel: growth ? () => context.go(AppRoutes.growthFunnel) : null,
        onOpenFlows: growth ? () => context.go(AppRoutes.growthFlows) : null,
        // Weekly reports: reports.money_ads only (specs/019 FR-003).
        onOpenWeekly: growth && weekly ? () => context.go(AppRoutes.growthWeekly) : null,
        // The owner's 30-second money view and the revenue-leak list (accounts round 2).
        onOpenMoneyGlance: () => context.go(AppRoutes.moneyGlance),
        onOpenNotInvoiced: () => context.go(AppRoutes.notInvoiced),
        onOpenInstalments: (readInstalmentsFactory(context)?.canSee ?? false)
            ? () => context.go(AppRoutes.instalmentsDue)
            : null,
      ),
    );
  }

  /// `/reports/:id?day&to&branch`: one report (a range from Growth's tiles, specs/019 FR-019).
  static Widget page(BuildContext context, GoRouterState s, {required DateTime Function() today}) {
    final ReportSpec<Object?>? spec = ReportCatalogue.byId(s.pathParameters['id'] ?? '');
    if (spec == null) {
      return const NotFoundScreen(inReports: true);
    }
    final ClinicRules rules = getIt<ClinicRulesWatcher>().current;
    final String? day = s.uri.queryParameters['day'];
    final String? branch = s.uri.queryParameters['branch'];
    final DateTime? on = day == null ? null : DateTime.tryParse(day);
    final String? toDay = s.uri.queryParameters['to'];
    final DateTime? until = toDay == null ? null : DateTime.tryParse(toDay);
    ReportFilter? initial;
    if (on != null || branch != null) {
      final ReportPeriod period = on == null
          ? ReportPeriod.of(
              spec.id == 'daily_summary' ? ReportPeriodPreset.today : ReportPeriodPreset.thisMonth,
              today(),
              weekStart: rules.weekStart,
            )
          : (until != null && until.isAfter(on)
                ? ReportPeriod.custom(on, until)
                : (ReportPeriod.day(on) == ReportPeriod.day(today())
                      ? ReportPeriod.of(ReportPeriodPreset.today, on)
                      : ReportPeriod.custom(on, on)));
      initial = ReportFilter(period: period, branchId: branch);
    }
    return BlocProvider<ReportCubit>(
      key: ValueKey<String>(s.uri.toString()),
      create: (_) => ReportCubit(
        spec: spec,
        today: today,
        weekStart: rules.weekStart,
        watchReport: getIt(),
        loadOptions: getIt(),
        initial: initial,
      )..start(),
      child: ReportPage(
        spec: spec,
        currency: rules.currency,
        exporter: exporter(context),
        onBack: () => context.go(_seesReports(context) ? AppRoutes.reports : AppRoutes.settings),
        onOpenRow: spec.id == 'cash_days' ? openOpenCashDay : null,
      ),
    );
  }

  /// Print (when the licence allows it, else it says why), and save as PDF or Excel.
  static ReportExporter exporter(BuildContext context) {
    final DocumentPrinter printer = getIt<DocumentPrinter>();
    return ReportExporter(
      print: (Uint8List bytes, String name) async {
        if (!printer.canPrint()) {
          if (context.mounted) {
            AppToast.show(context, message: LicenceStrings.printOff.tr(), tone: AppTone.warning);
          }
          return true;
        }
        return printer.print(bytes, name: name);
      },
      saveFile: printer.saveFile,
      logo: getIt.isRegistered<LogoCache>() ? () => getIt<LogoCache>().bytes() : null,
      canExport: _canExport(context),
    );
  }

  /// The Reports home is for `reports.view`; a cashier who read the Cash days report goes back to Settings.
  static bool _seesReports(BuildContext context) {
    final SessionBloc? bloc = context.read<SessionBloc?>();
    if (bloc == null) {
      return true;
    }
    final SessionState s = bloc.state;
    return s is! SessionUnlocked || canSee(s.member);
  }

  /// `reports.export`; without a session (development, plain tests) files are allowed.
  static bool _canExport(BuildContext context) {
    final SessionBloc? bloc = context.read<SessionBloc?>();
    if (bloc == null) {
      return true;
    }
    final SessionState s = bloc.state;
    return s is SessionUnlocked && s.member.can(Permission.reportsExport);
  }
}
