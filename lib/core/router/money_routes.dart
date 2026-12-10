import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/router/doctor_pay_route.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/features/doctor_pay/presentation/doctor_pay_factory.dart';
import 'package:synapse/features/doctor_pay/presentation/manager/money_cubit.dart';
import 'package:synapse/features/doctor_pay/presentation/manager/statement_cubit.dart';
import 'package:synapse/features/doctor_pay/presentation/money_screen.dart';
import 'package:synapse/features/doctor_pay/presentation/statement_screen.dart';
import 'package:synapse/features/shell/presentation/no_access_screen.dart';

/// The Money tab (`/money`) and a doctor's statement (`/money/doctor/:id?from&to`), specs/015 US3
/// and US4. [page] wraps a screen the way the router does; [member] reads the unlocked member
/// (null without a session: no gating when [lock] is false).
List<RouteBase> moneyRoutes({
  required bool lock,
  required Page<void> Function(GoRouterState state, Widget child) page,
  required CurrentMember? Function(BuildContext context) member,
}) {
  bool allowed(BuildContext c) => !lock || canOpenMoney(member(c));
  return <RouteBase>[
    GoRoute(
      path: AppRoutes.money,
      pageBuilder: (BuildContext c, GoRouterState s) => page(
        s,
        SessionBuilder(
          builder: (BuildContext c) {
            final DoctorPayFactory? f = readDoctorPayFactory(c);
            if (!allowed(c) || f == null) {
              return denied(c, roles: const <RoleKey>[RoleKey.owner, RoleKey.accountant]);
            }
            return BlocProvider<MoneyCubit>(
              create: (_) => f.createMoneyCubit()..start(),
              child: MoneyScreen(
                currency: CurrencyCode.of(f.currency),
                onStatement: (BuildContext ctx, String id) => ctx.go(AppRoutes.moneyDoctorOf(id)),
                // The pay arrangement page (specs/015 US1) sits under Settings › Doctors.
                onSetPay: f.canManage
                    ? (BuildContext ctx, String id) => ctx.go('/settings/doctors/$id/pay')
                    : null,
              ),
            );
          },
        ),
      ),
    ),
    GoRoute(
      path: AppRoutes.moneyDoctor,
      pageBuilder: (BuildContext c, GoRouterState s) => page(
        s,
        SessionBuilder(
          builder: (BuildContext c) {
            final DoctorPayFactory? f = readDoctorPayFactory(c);
            final String id = s.pathParameters['id'] ?? '';
            if (!allowed(c) || f == null || id.isEmpty || !f.canSeeEarnings) {
              return denied(c, roles: const <RoleKey>[RoleKey.owner, RoleKey.accountant]);
            }
            return BlocProvider<StatementCubit>(
              key: ValueKey<String>(s.uri.toString()),
              create: (_) => f.createStatementCubit(
                id,
                from: s.uri.queryParameters['from'],
                to: s.uri.queryParameters['to'],
              )..start(),
              child: FutureBuilder<String>(
                future: f.doctorName(id),
                builder: (BuildContext context, AsyncSnapshot<String> name) => StatementScreen(
                  doctorId: id,
                  doctorName: name.data ?? '',
                  currency: CurrencyCode.of(f.currency),
                  // Back to the Money page (the statement opens from it, the desk and reports).
                  leading: AppIconButton(
                    key: const ValueKey<String>('statement_back'),
                    icon: AppIcons.back(context),
                    tooltip: CommonStrings.back.tr(),
                    onPressed: () => context.go(AppRoutes.money),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    ),
  ];
}
