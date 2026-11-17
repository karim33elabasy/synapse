import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/features/patients/domain/entities/timeline_entry.dart';
import 'package:synapse/features/patients/presentation/manager/timeline_cubit.dart';

void main() {
  test('all groups save as an empty value and read back as all', () {
    final Set<TimelineGroup> all = TimelineGroup.values.toSet();
    expect(TimelineCubit.encodeGroups(all), '');
    expect(TimelineCubit.decodeGroups(''), all);
    expect(TimelineCubit.decodeGroups(null), all);
  });

  test('a subset round-trips; unknown values are ignored', () {
    final Set<TimelineGroup> some = <TimelineGroup>{TimelineGroup.money, TimelineGroup.visits};
    final String saved = TimelineCubit.encodeGroups(some);
    expect(saved, 'money,visits');
    expect(TimelineCubit.decodeGroups(saved), some);
    expect(TimelineCubit.decodeGroups('money,bogus'), <TimelineGroup>{TimelineGroup.money});
    expect(TimelineCubit.decodeGroups('bogus'), TimelineGroup.values.toSet());
  });

  test('a merged id redirects to its root with the opened code', () {
    expect(AppRoutes.patientFromMerged('root-1', 'P-12'), '/patients/root-1?from=P-12');
  });
}
