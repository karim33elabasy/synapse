import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:provider/single_child_widget.dart';
import 'package:synapse/core/alerts/manager/alerts_cubit.dart';
import 'package:synapse/core/settings/manager/theme_cubit.dart';
import 'package:synapse/core/utils/services_locator.dart';

/// App-wide cubits only. Everything else is provided at its route.
class AppProviders extends StatelessWidget {
  const AppProviders({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: <SingleChildWidget>[
        BlocProvider<AlertsCubit>(
          create: (_) => AlertsCubit(
            watchAlertsUsecase: getIt(),
            raiseAlertUsecase: getIt(),
            markAlertsReadUsecase: getIt(),
          )..watch(),
        ),
        BlocProvider<ThemeCubit>(
          create: (_) =>
              ThemeCubit(watchThemeModeUsecase: getIt(), setThemeModeUsecase: getIt())..watch(),
        ),
      ],
      child: child,
    );
  }
}
