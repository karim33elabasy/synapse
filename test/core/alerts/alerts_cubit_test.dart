import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/alerts/data/alerts_repo_impl.dart';
import 'package:synapse/core/alerts/data/alerts_service.dart';
import 'package:synapse/core/alerts/domain/alert_entity.dart';
import 'package:synapse/core/alerts/domain/alerts_usecases.dart';
import 'package:synapse/core/alerts/manager/alerts_cubit.dart';
import 'package:synapse/core/failure/failure.dart';

class _Service implements AlertsService {
  int shown = 0;
  bool fail = false;

  @override
  Future<void> show({required int id, required String title, String? body, String? route}) async {
    shown++;
    if (fail) {
      throw StateError('toast failed');
    }
  }
}

AlertsCubit _cubit(_Service s) {
  final AlertsRepoImpl repo = AlertsRepoImpl(service: s);
  return AlertsCubit(
    watchAlertsUsecase: WatchAlertsUsecase(repo: repo),
    raiseAlertUsecase: RaiseAlertUsecase(repo: repo),
    markAlertsReadUsecase: MarkAlertsReadUsecase(repo: repo),
  )..watch();
}

void main() {
  test('raising adds to the list once and calls the notification once', () async {
    final _Service s = _Service();
    final AlertsCubit c = _cubit(s);
    await Future<void>.delayed(Duration.zero);
    await c.raise(AlertEntity.fake);
    await Future<void>.delayed(Duration.zero);
    expect(c.state.length, 1);
    expect(c.unread, 1);
    expect(s.shown, 1);
    await c.close();
  });

  test('markAllRead clears the unread count', () async {
    final AlertsCubit c = _cubit(_Service());
    await Future<void>.delayed(Duration.zero);
    await c.raise(AlertEntity.fake);
    await c.markAllRead();
    await Future<void>.delayed(Duration.zero);
    expect(c.unread, 0);
    expect(c.state.single.isRead, isTrue);
    await c.close();
  });

  test('a failing notification still adds the alert and reports success', () async {
    final _Service s = _Service()..fail = true;
    final AlertsRepoImpl repo = AlertsRepoImpl(service: s);
    final Either<Failure, void> r = await repo.raiseAlert(alert: AlertEntity.fake);
    expect(r.isRight(), isTrue);
    final Either<Failure, List<AlertEntity>> list = await repo.watchAlerts().first;
    expect(list.getOrElse(() => <AlertEntity>[]).length, 1);
  });
}
