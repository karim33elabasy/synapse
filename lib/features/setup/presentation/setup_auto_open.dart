import 'dart:async';

import 'package:dartz/dartz.dart' show Either;
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/setup/domain/setup_status.dart';
import 'package:synapse/features/setup/domain/setup_usecases.dart';

/// Opens the setup guide once, on a new clinic (no services and no doctors yet), for the owner,
/// unless it was skipped on this PC. It never opens again in the same run of the app.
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
        final bool fresh = s.services == 0 && s.doctors == 0;
        if (!SetupAutoOpen._shown && fresh && !s.dismissed && mounted) {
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
