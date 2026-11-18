import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/features/doctor_day/domain/entities/day_board.dart';
import 'package:synapse/features/doctor_day/domain/usecases/doctor_day_usecases.dart';

/// Each doctor's patients and override at a branch on one day, live (the Doctors tab's Today view).
class DayBoardCubit extends StreamCubit<DayBoard> {
  DayBoardCubit({required this.watchUsecase});

  final WatchDayBoardUsecase watchUsecase;

  void watch(String branchId, String date) =>
      listenTo(watchUsecase(params: (branchId: branchId, date: date)));
}
