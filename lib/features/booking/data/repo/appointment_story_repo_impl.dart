import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/booking/data/datasources/appointment_story_datasource.dart';
import 'package:synapse/features/booking/domain/entities/appointment_story.dart';
import 'package:synapse/features/booking/domain/usecases/appointment_story_usecase.dart';

class AppointmentStoryRepoImpl with RepoExecutor implements AppointmentStoryRepo {
  AppointmentStoryRepoImpl({required this.datasource});

  final AppointmentStoryDatasource datasource;

  @override
  Stream<Either<Failure, AppointmentStory?>> watch(String appointmentId) =>
      executeStream(() => datasource.watch(appointmentId));
}
