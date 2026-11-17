import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/licence/data/licence_local_datasource.dart';
import 'package:synapse/core/licence/data/licence_repository_impl.dart';
import 'package:synapse/core/licence/domain/entities/licence_period.dart';

class _Db extends Mock implements AppDatabase {}

void main() {
  test('a read error reaches listeners as a Left, and rows are scoped to the clinic', () async {
    final _Db db = _Db();
    String? sql;
    List<Object?>? args;
    when(() => db.watch(any(), parameters: any(named: 'parameters'))).thenAnswer((Invocation i) {
      sql = i.positionalArguments.first as String;
      args = i.namedArguments[#parameters] as List<Object?>?;
      return Stream<List<DbRow>>.error(StateError('disk'));
    });
    final LicenceRepositoryImpl repo = LicenceRepositoryImpl(
      local: LicenceLocalDatasource(db: db, orgId: () => 'org-1'),
    );

    final List<Either<Failure, List<LicencePeriod>>> got = await repo.watchPeriods().toList();

    expect(got, hasLength(1));
    expect(got.single.isLeft(), isTrue);
    expect(sql, contains('org_id = ?'));
    expect(args, <Object?>['org-1']);
  });
}
