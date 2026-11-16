import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/licence/domain/entities/licence_view.dart';
import 'package:synapse/core/licence/domain/licence_repository.dart';
import 'package:synapse/core/licence/domain/reminder_rule.dart';
import 'package:synapse/core/usecases/main_usecase.dart';

class CheckReminderParams extends Equatable {
  const CheckReminderParams({
    required this.memberId,
    required this.view,
    required this.canManageClinic,
    required this.today,
  });

  final String memberId;
  final LicenceView view;
  final bool canManageClinic;
  final DateTime today;

  @override
  List<Object?> get props => <Object?>[memberId, view, canManageClinic, today];
}

/// True when [CheckReminderParams.memberId] should see the reminder now.
class CheckReminder extends MainUsecase<bool, CheckReminderParams> {
  const CheckReminder({required this.repo});

  final LicenceRepository repo;

  @override
  Future<Either<Failure, bool>> call({required CheckReminderParams params}) async {
    if (!params.canManageClinic) {
      return const Right<Failure, bool>(false);
    }
    final Either<Failure, DateTime?> last = await repo.readReminded(params.memberId);
    return last.map(
      (DateTime? d) => ReminderRule.due(
        params.view,
        canManageClinic: params.canManageClinic,
        lastReminded: d,
        today: params.today,
      ),
    );
  }
}
