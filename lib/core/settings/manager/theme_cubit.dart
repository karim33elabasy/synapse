import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/settings/domain/theme_mode_setting.dart';
import 'package:synapse/core/settings/domain/theme_usecases.dart';
import 'package:synapse/core/usecases/main_usecase.dart';

/// App-wide appearance. State is the current mode; light until the stored one arrives.
class ThemeCubit extends Cubit<ThemeModeSetting> {
  ThemeCubit({
    required this.watchThemeModeUsecase,
    required this.setThemeModeUsecase,
  }) : super(ThemeModeSetting.light);

  final WatchThemeModeUsecase watchThemeModeUsecase;
  final SetThemeModeUsecase setThemeModeUsecase;

  StreamSubscription<Either<Failure, ThemeModeSetting>>? _subscription;

  void watch() {
    _subscription?.cancel();
    _subscription = watchThemeModeUsecase(params: const NoParams()).listen((
      Either<Failure, ThemeModeSetting> result,
    ) {
      result.fold((Failure _) {}, emit);
    });
  }

  Future<void> setThemeMode(ThemeModeSetting mode) async {
    emit(mode);
    await setThemeModeUsecase(params: mode);
  }

  Future<void> toggle() {
    return setThemeMode(
      state == ThemeModeSetting.dark
          ? ThemeModeSetting.light
          : ThemeModeSetting.dark,
    );
  }

  @override
  Future<void> close() {
    _subscription?.cancel();
    return super.close();
  }
}
