import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/licence/domain/entities/licence_period.dart';
import 'package:synapse/core/licence/domain/licence_repository.dart';
import 'package:synapse/core/usecases/main_usecase.dart';

/// Every licence period of the clinic, newest first by start date, then by when it was recorded.
class WatchLicenceHistory extends StreamUsecase<List<LicencePeriod>, NoParams> {
  const WatchLicenceHistory({required this.repo});

  final LicenceRepository repo;

  @override
  Stream<Either<Failure, List<LicencePeriod>>> call({required NoParams params}) {
    return repo.watchPeriods().map(
      (Either<Failure, List<LicencePeriod>> r) => r.map((List<LicencePeriod> rows) {
        final List<LicencePeriod> sorted = List<LicencePeriod>.of(rows)
          ..sort((LicencePeriod a, LicencePeriod b) {
            final int byStart = b.startsOn.compareTo(a.startsOn);
            return byStart != 0 ? byStart : b.createdAt.compareTo(a.createdAt);
          });
        return sorted;
      }),
    );
  }
}
