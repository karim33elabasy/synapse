import 'package:synapse/core/licence/domain/entities/licence_period.dart';
import 'package:synapse/core/licence/domain/usecases/watch_licence_history.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';

/// The licence periods of the clinic, live, for the History table.
class LicencePageCubit extends StreamCubit<List<LicencePeriod>> {
  LicencePageCubit({required this.watchHistory});

  final WatchLicenceHistory watchHistory;

  void watch() => listenTo(watchHistory(params: const NoParams()));
}
