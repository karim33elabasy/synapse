import 'dart:async';

import 'package:dartz/dartz.dart' show Either;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/db/practice_sandbox.dart';
import 'package:synapse/core/strings/setup_strings.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/setup/domain/setup_status.dart';
import 'package:synapse/features/setup/domain/setup_usecases.dart';

/// Opens the setup guide once per start of the app for a member who may set up the clinic, until the
/// guide is finished (clinic-wide) or skipped on this PC. Never during practice.
/// Between starts, the setup bar above every screen (`SetupBanner`) brings them back to it.
class SetupAutoOpen extends StatefulWidget {
  const SetupAutoOpen({required this.child, this.watchUsecase, this.finishUsecase, super.key});

  /// Null when the member may not set up the clinic (nothing happens then).
  final WatchSetupStatusUsecase? watchUsecase;

  /// "Mark finished" for a clinic that already works without the guide.
  final FinishSetupUsecase? finishUsecase;
  final Widget child;

  static bool _shown = false;

  @override
  State<SetupAutoOpen> createState() => _SetupAutoOpenState();
}

class _SetupAutoOpenState extends State<SetupAutoOpen> {
  StreamSubscription<Either<Failure, SetupStatus>>? _sub;

  @override
  void initState() {
    super.initState();
    final WatchSetupStatusUsecase? w = widget.watchUsecase;
    if (w == null || SetupAutoOpen._shown) {
      return;
    }
    _sub = w(params: const NoParams()).listen((Either<Failure, SetupStatus> r) {
      r.fold((_) {}, (SetupStatus s) {
        unawaited(_sub?.cancel());
        if (SetupAutoOpen._shown || !mounted || PracticeSandbox.active.value) {
          return;
        }
        SetupAutoOpen._shown = true;
        if (s.reviewMode || s.dismissed) {
          return;
        }
        if (s.looksMigrated && widget.finishUsecase != null) {
          unawaited(_askMigrated());
          return;
        }
        GoRouter.of(context).go(AppRoutes.setup);
      });
    });
  }

  /// A clinic that already works (services, doctors and bookings) but never finished the guide:
  /// one question instead of the guide.
  Future<void> _askMigrated() async {
    final GoRouter router = GoRouter.of(context);
    final bool? finish = await showAppDialog<bool>(
      context,
      builder: (BuildContext d) => AppDialog(
        title: SetupStrings.migratedTitle.tr(),
        body: Text(SetupStrings.migratedBody.tr()),
        actions: <Widget>[
          AppButton(
            key: const ValueKey<String>('setup_migrated_open'),
            label: SetupStrings.migratedOpen.tr(),
            variant: AppButtonVariant.secondary,
            onPressed: () => Navigator.of(d).pop(false),
          ),
          AppButton(
            key: const ValueKey<String>('setup_migrated_finish'),
            label: SetupStrings.migratedFinish.tr(),
            onPressed: () => Navigator.of(d).pop(true),
          ),
        ],
      ),
    );
    if (finish == true) {
      await widget.finishUsecase!(params: const NoParams());
    } else if (finish == false) {
      router.go(AppRoutes.setup);
    }
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
