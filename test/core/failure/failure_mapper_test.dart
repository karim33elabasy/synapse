import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/failure_mapper.dart';

void main() {
  test('storage locked exception maps to StorageLockedFailure', () {
    expect(
      FailureMapper.map(const StorageLockedException(), StackTrace.empty),
      isA<StorageLockedFailure>(),
    );
  });

  test('not found maps to NotFoundFailure', () {
    expect(
      FailureMapper.map(const NotFoundException(), StackTrace.empty),
      isA<NotFoundFailure>(),
    );
  });

  test(
    'a patient name inside an exception message never reaches the failure',
    () {
      final Failure f = FailureMapper.map(
        Exception('could not save patient Ahmed Mostafa 01012345678'),
        StackTrace.empty,
      );
      expect(f.errorMessage, isNot(contains('Ahmed')));
      expect(f.errorMessage, isNot(contains('0101')));
      expect(f.messageKey, 'errors.generic');
      expect(f.toString(), isNot(contains('Ahmed')));
    },
  );

  test('storage exception keeps only its type', () {
    final Failure f = FailureMapper.map(
      const StorageException('SqliteException'),
      StackTrace.empty,
    );
    expect(f, isA<StorageFailure>());
    expect(f.errorMessage, 'SqliteException');
  });

  test('a Failure passes through unchanged', () {
    const Failure v = ValidationFailure(field: 'name', messageKey: 'x');
    expect(FailureMapper.map(v, StackTrace.empty), same(v));
  });
}
