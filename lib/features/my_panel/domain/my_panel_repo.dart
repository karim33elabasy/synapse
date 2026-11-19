import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/my_panel/domain/my_profile.dart';

abstract class MyPanelRepo {
  /// The member's own details, live (offline).
  Stream<Either<Failure, MyProfile?>> watchProfile({required String memberId});

  /// Online (`set_my_gender`, the member's own row only, audited). Also kept on this PC so the
  /// lock screen speaks to them the right way before the next sync.
  Future<Either<Failure, Unit>> setMyGender({required SetMyGenderParams params});

  /// Online (`set_my_language`, every member row of the account): the language follows the
  /// person to every PC. Also kept on this PC for the lock screen before the next sync.
  Future<Either<Failure, Unit>> setMyLanguage({required SetMyLanguageParams params});
}

class WatchMyProfileUsecase extends StreamUsecase<MyProfile?, String> {
  const WatchMyProfileUsecase({required this.repo});

  final MyPanelRepo repo;

  @override
  Stream<Either<Failure, MyProfile?>> call({required String params}) =>
      repo.watchProfile(memberId: params);
}

class SetMyGenderUsecase extends MainUsecase<Unit, SetMyGenderParams> {
  const SetMyGenderUsecase({required this.repo});

  final MyPanelRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required SetMyGenderParams params}) =>
      repo.setMyGender(params: params);
}

class SetMyLanguageUsecase extends MainUsecase<Unit, SetMyLanguageParams> {
  const SetMyLanguageUsecase({required this.repo});

  final MyPanelRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required SetMyLanguageParams params}) =>
      repo.setMyLanguage(params: params);
}
