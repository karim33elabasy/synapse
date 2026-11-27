import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/booking/domain/entities/appointment_story.dart';

/// Reads an appointment's story (review A item 22).
abstract class AppointmentStoryRepo {
  Stream<Either<Failure, AppointmentStory?>> watch(String appointmentId);
}

/// The story of one appointment, live; null when the appointment is not on this PC.
class WatchAppointmentStoryUsecase extends StreamUsecase<AppointmentStory?, String> {
  const WatchAppointmentStoryUsecase({required this.repo});

  final AppointmentStoryRepo repo;

  @override
  Stream<Either<Failure, AppointmentStory?>> call({required String params}) => repo.watch(params);
}
