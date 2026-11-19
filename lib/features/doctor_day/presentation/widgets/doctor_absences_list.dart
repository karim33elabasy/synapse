import 'package:dartz/dartz.dart' show Either;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_entity.dart';
import 'package:synapse/features/doctor_day/presentation/absence_actions.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/absence_look.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/day_action_row.dart';

/// A doctor's absences ahead, each opening its screen (specs/011 US1). Nothing when there are none.
class DoctorAbsencesList extends StatefulWidget {
  const DoctorAbsencesList({
    required this.actions,
    required this.doctorId,
    required this.onOpen,
    super.key,
  });

  final AbsenceActions actions;
  final String doctorId;
  final ValueChanged<String> onOpen;

  @override
  State<DoctorAbsencesList> createState() => _DoctorAbsencesListState();
}

class _DoctorAbsencesListState extends State<DoctorAbsencesList> {
  late final Stream<Either<Failure, List<AbsenceEntity>>> _stream = widget.actions.watchOfDoctor(
    params: widget.doctorId,
  );

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Either<Failure, List<AbsenceEntity>>>(
      stream: _stream,
      builder: (BuildContext context, AsyncSnapshot<Either<Failure, List<AbsenceEntity>>> snap) {
        final List<AbsenceEntity> list = <AbsenceEntity>[
          for (final AbsenceEntity a
              in snap.data?.getOrElse(() => const <AbsenceEntity>[]) ?? const <AbsenceEntity>[])
            if (!a.isEnded) a,
        ];
        if (list.isEmpty) {
          return const SizedBox.shrink();
        }
        final String lang = context.locale.languageCode;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.s8,
          children: <Widget>[
            Text(DoctorsStrings.absActList.tr(), style: context.type.subtitle),
            for (final AbsenceEntity a in list)
              DayActionRow(
                key: ValueKey<String>('doctor_absence_${a.id}'),
                icon: AppIcons.calendar,
                title: absenceDatesText(a, lang),
                subtitle: absenceReasonLabel(a.reason),
                onPressed: () => widget.onOpen(a.id),
              ),
          ],
        );
      },
    );
  }
}
