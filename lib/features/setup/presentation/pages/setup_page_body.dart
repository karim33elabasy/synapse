import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/setup_strings.dart';
import 'package:synapse/features/setup/domain/setup_status.dart';
import 'package:synapse/features/setup/presentation/pages/booking_style_page.dart';
import 'package:synapse/features/setup/presentation/pages/doctors_page.dart';
import 'package:synapse/features/setup/presentation/pages/identity_page.dart';
import 'package:synapse/features/setup/presentation/pages/ready_page.dart';
import 'package:synapse/features/setup/presentation/setup_screen.dart';
import 'package:synapse/features/setup/presentation/widgets/setup_open_body.dart';

/// The content of one page of the guide.
class SetupPageBody extends StatelessWidget {
  const SetupPageBody({
    required this.page,
    required this.status,
    required this.access,
    required this.onGoTo,
    super.key,
  });

  final SetupPage page;
  final SetupStatus status;
  final SetupAccess access;
  final ValueChanged<SetupPage> onGoTo;

  /// Opens the screen where [page] is filled in. The page is remembered first, so "Continue" on
  /// the bar above that screen comes back here (or to the next page once this one is done).
  static void open(BuildContext context, SetupPage page, String route) {
    unawaited(context.read<SetupCubit>().remember(page));
    context.go(route);
  }

  @override
  Widget build(BuildContext context) {
    final SetupStatus s = status;
    final bool review = s.reviewMode;
    switch (page) {
      case SetupPage.identity:
        return IdentityPage(status: s, reviewMode: review);
      case SetupPage.branches:
        return SetupOpenBody(
          lines: <SetupLine>[
            SetupLine(
              done: s.isPageDone(page),
              text: SetupStrings.branchesCount.tr(args: <String>['${s.activeBranches}']),
            ),
          ],
          buttonKey: 'setup_open_branches',
          buttonLabel: SetupStrings.branchesOpen.tr(),
          primary: false,
          onOpen: () => open(context, page, AppRoutes.thisPc),
        );
      case SetupPage.specialties:
        return SetupOpenBody(
          lines: <SetupLine>[
            SetupLine(
              done: s.services > 0,
              text: s.services > 0
                  ? SetupStrings.specCount.tr(args: <String>['${s.services}'])
                  : SetupStrings.specNone.tr(),
            ),
          ],
          buttonKey: 'setup_open_specialties',
          buttonLabel: SetupStrings.specOpen.tr(),
          primary: !s.isPageDone(page),
          onOpen: () => open(context, page, AppRoutes.catalog),
        );
      case SetupPage.prices:
        return SetupOpenBody(
          lines: <SetupLine>[
            SetupLine(
              done: s.isPageDone(page),
              text: s.services == 0
                  ? SetupStrings.priceNoServices.tr()
                  : s.unpriced == 0
                  ? SetupStrings.priceDone.tr()
                  : SetupStrings.priceMissing.tr(args: <String>['${s.unpriced}']),
            ),
          ],
          buttonKey: 'setup_open_prices',
          buttonLabel: SetupStrings.priceOpen.tr(),
          primary: !s.isPageDone(page),
          onOpen: s.services == 0 ? null : () => open(context, page, AppRoutes.priceEntry),
        );
      case SetupPage.doctors:
        return DoctorsPage(status: s, onOpen: () => open(context, page, AppRoutes.doctors));
      case SetupPage.bookingStyle:
        return BookingStylePage(status: s, access: access);
      case SetupPage.money:
        return SetupOpenBody(
          lines: const <SetupLine>[],
          buttonKey: 'setup_open_money',
          buttonLabel: SetupStrings.moneyOpen.tr(),
          primary: false,
          onOpen: () => open(context, page, AppRoutes.moneySettings),
        );
      case SetupPage.staff:
        return SetupOpenBody(
          lines: <SetupLine>[
            SetupLine(
              done: s.deskMembers > 0,
              text: s.staff > 1
                  ? SetupStrings.staffCount.tr(args: <String>['${s.staff}'])
                  : SetupStrings.staffOnlyYou.tr(),
            ),
          ],
          buttonKey: 'setup_open_staff',
          buttonLabel: SetupStrings.staffOpen.tr(),
          primary: false,
          onOpen: () => open(context, page, AppRoutes.staff),
        );
      case SetupPage.finish:
        return ReadyPage(status: s, access: access, onGoTo: onGoTo);
    }
  }
}
