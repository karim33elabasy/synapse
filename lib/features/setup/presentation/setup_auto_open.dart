import 'dart:async';

import 'package:dartz/dartz.dart' show Either;
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/setup/domain/setup_status.dart';
import 'package:synapse/features/setup/domain/setup_usecases.dart';

/// Opens the setup guide once per start of the app for the owner, until they press "I finished the setup".
/// Between starts, the setup bar above every screen (`SetupBanner`) brings them back to it.
class SetupAutoOpen extends StatefulWidget {
  const SetupAutoOpen({required this.child, this.watchUsecase, super.key});

  /// Null when the member may not set up the clinic (nothing happens then).
  final WatchSetupStatusUsecase? watchUsecase;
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
        if (!SetupAutoOpen._shown && !s.dismissed && mounted) {
          SetupAutoOpen._shown = true;
          GoRouter.of(context).go(AppRoutes.setup);
        }
      });
    });
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
