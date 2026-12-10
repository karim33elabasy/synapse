import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/region/clinic_rules_watcher.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/billing_strings.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/billing/data/visit_cancel_service.dart';
import 'package:synapse/features/billing/presentation/widgets/cancel_visit_dialog.dart';
import 'package:synapse/features/desk/domain/to_pay.dart';
import 'package:synapse/features/desk/presentation/desk_money.dart';
import 'package:synapse/features/instalments/presentation/instalments_due_screen.dart';
import 'package:synapse/features/instalments/presentation/instalments_factory.dart';
import 'package:synapse/features/instalments/presentation/instalments_leak.dart';
import 'package:synapse/features/money_glance/domain/money_glance.dart';
import 'package:synapse/features/money_glance/domain/money_glance_repo.dart';
import 'package:synapse/features/money_glance/presentation/manager/money_glance_cubit.dart';
import 'package:synapse/features/money_glance/presentation/money_glance_screen.dart';
import 'package:synapse/features/money_glance/presentation/not_invoiced_screen.dart';
import 'package:synapse/features/reports/domain/report_spec.dart';
import 'package:synapse/features/shell/presentation/no_access_screen.dart';

/// Reports › Money at a glance and Visits not invoiced (accounts round 2). Matched before `/reports/:id`.
///
/// The glance needs `reports.view`: those roles' PCs receive every payment (readiness D1), so the
/// figures are never worked out from part of the rows. The list of visits not invoiced reads visits
/// and invoices only, so reception (billing.issue / billing.collect) may open it too.
List<RouteBase> moneyGlanceRoutes({
  required bool lock,
  required Page<void> Function(GoRouterState state, Widget child) page,
  required CurrentMember? Function(BuildContext context) member,
  required DateTime Function() today,
}) {
  bool can(BuildContext c, Permission p) => !lock || (member(c)?.can(p) ?? false);
  ReportPeriod? rangeOf(GoRouterState s) {
    final DateTime? from = DateTime.tryParse(s.uri.queryParameters['from'] ?? '');
    final DateTime? to = DateTime.tryParse(s.uri.queryParameters['to'] ?? '');
    return from == null ? null : ReportPeriod.custom(from, to ?? from);
  }

  return <RouteBase>[
    GoRoute(
      path: AppRoutes.moneyGlance,
      pageBuilder: (BuildContext _, GoRouterState s) => reactivePage(page, s, (
        BuildContext c,
        Widget Function(GoRouterState, Widget) page,
      ) {
        if (!can(c, Permission.reportsView)) {
          return page(s, denied(c, roles: const <RoleKey>[RoleKey.owner, RoleKey.accountant]));
        }
        final ClinicRules rules = getIt<ClinicRulesWatcher>().current;
        return page(
          s,
          BlocProvider<MoneyGlanceCubit>(
            create: (_) => MoneyGlanceCubit(
              period: ReportPeriod.of(
                ReportPeriodPreset.thisMonth,
                today(),
                weekStart: rules.weekStart,
              ),
              branchId: s.uri.queryParameters['branch'],
              watch: (GlanceRange r) => getIt<WatchMoneyGlanceUsecase>()(params: r),
              loadOptions: getIt(),
              today: today,
              weekStart: rules.weekStart,
            )..start(),
            child: MoneyGlanceScreen(
              currency: rules.currency,
              onBack: () => c.go(AppRoutes.reports),
              actions: GlanceActions(
                collect: can(c, Permission.billingCollect)
                    ? (BuildContext ctx, String contactId) async {
                        await collectFromPatient(ctx, contactId: contactId);
                      }
                    : null,
                openDebts: (GlanceRange r) =>
                    c.go(AppRoutes.reportOf('debts', day: r.toDay, branchId: r.branchId)),
                openNotInvoiced: (GlanceRange r) => c.go(
                  AppRoutes.notInvoicedOf(from: r.fromDay, to: r.toDay, branchId: r.branchId),
                ),
                openReview: can(c, Permission.billingReview) ? () => c.go(AppRoutes.review) : null,
                openCashDays: (GlanceRange r) => c.go(
                  AppRoutes.reportOf(
                    'cash_days',
                    day: r.fromDay,
                    to: r.toDay,
                    branchId: r.branchId,
                  ),
                ),
                openVendors: () => c.go(AppRoutes.vendors),
                instalments: switch (readInstalmentsFactory(c)) {
                  final InstalmentsFactory f when f.canSee => (String? branchId) => InstalmentsLeak(
                    factory: f,
                    branchId: branchId,
                    openList: () => c.go(AppRoutes.instalmentsDue),
                  ),
                  _ => null,
                },
              ),
            ),
          ),
        );
      }),
    ),
    // specs/032 §D: "Instalments due" for the roles whose PC holds the payments.
    GoRoute(
      path: AppRoutes.instalmentsDue,
      pageBuilder: (BuildContext _, GoRouterState s) =>
          reactivePage(page, s, (BuildContext c, Widget Function(GoRouterState, Widget) page) {
            final InstalmentsFactory? f = readInstalmentsFactory(c);
            if (f == null || !f.canSee) {
              return page(s, denied(c, roles: const <RoleKey>[RoleKey.owner, RoleKey.accountant]));
            }
            return page(
              s,
              InstalmentsDueScreen(
                factory: f,
                onBack: can(c, Permission.reportsView) ? () => c.go(AppRoutes.moneyGlance) : null,
              ),
            );
          }),
    ),
    GoRoute(
      path: AppRoutes.notInvoiced,
      pageBuilder: (BuildContext _, GoRouterState s) => reactivePage(page, s, (
        BuildContext c,
        Widget Function(GoRouterState, Widget) page,
      ) {
        final bool reports = can(c, Permission.reportsView);
        final bool issues = can(c, Permission.billingIssue) || can(c, Permission.billingCollect);
        if (!reports && !issues) {
          return page(s, denied(c, roles: const <RoleKey>[RoleKey.owner, RoleKey.accountant]));
        }
        final ClinicRules rules = getIt<ClinicRulesWatcher>().current;
        return page(
          s,
          BlocProvider<NotInvoicedCubit>(
            create: (_) => NotInvoicedCubit(
              period:
                  rangeOf(s) ??
                  ReportPeriod.of(
                    ReportPeriodPreset.thisMonth,
                    today(),
                    weekStart: rules.weekStart,
                  ),
              branchId: s.uri.queryParameters['branch'],
              watch: (GlanceRange r) => getIt<WatchNotInvoicedUsecase>()(params: r),
              loadOptions: getIt(),
              today: today,
              weekStart: rules.weekStart,
            )..start(),
            child: NotInvoicedScreen(
              currency: rules.currency,
              onBack: reports ? () => c.go(AppRoutes.moneyGlance) : null,
              onCancelVisit:
                  can(c, Permission.billingVoid) && getIt.isRegistered<VisitCancelService>()
                  ? (BuildContext ctx, NotInvoicedVisit v) async {
                      final bool done = await showCancelVisitDialog(
                        ctx,
                        patientName: v.patientName,
                        onCancel: (String why) =>
                            getIt<VisitCancelService>().cancel(v.visitId!, why),
                      );
                      if (done && ctx.mounted) {
                        AppToast.show(
                          ctx,
                          message: BillingStrings.cancelVisitDone.tr(),
                          tone: AppTone.success,
                        );
                      }
                    }
                  : null,
              onBill: issues
                  ? (BuildContext ctx, NotInvoicedVisit v) => settleToPay(
                      ctx,
                      ToPayRow(
                        visitId: v.visitId ?? '',
                        patientName: v.patientName,
                        balance: v.expectedMinor,
                        contactId: v.contactId,
                        doctorId: v.doctorId,
                        appointmentId: v.appointmentId,
                        step: ToPayStep.checkout,
                        key: v.key,
                      ),
                      v.branchId,
                    )
                  : null,
            ),
          ),
        );
      }),
    ),
  ];
}
