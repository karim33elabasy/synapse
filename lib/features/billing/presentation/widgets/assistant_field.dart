import 'dart:async';

import 'package:dartz/dartz.dart' show Either;
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/doctor_pay_strings.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/usecases/doctor_usecases.dart';

/// "Assisted by" on an invoice line (specs/015 T057): an optional second doctor (an assistant or an
/// anaesthetist), saved as `invoice_lines.assistant_id`; they earn by their own plan's assistant
/// share when the line is paid.
class AssistantField extends StatefulWidget {
  const AssistantField({
    required this.watch,
    required this.value,
    required this.onChanged,
    this.exceptId,
    super.key,
  });

  final WatchDoctorsUsecase watch;
  final String? value;
  final ValueChanged<String?> onChanged;

  /// The doctor of the visit (not offered as their own assistant).
  final String? exceptId;

  @override
  State<AssistantField> createState() => _AssistantFieldState();
}

class _AssistantFieldState extends State<AssistantField> {
  StreamSubscription<Either<Failure, List<DoctorEntity>>>? _sub;
  List<DoctorEntity> _doctors = const <DoctorEntity>[];

  @override
  void initState() {
    super.initState();
    _sub = widget
        .watch(params: const WatchDoctorsParams())
        .listen(
          (Either<Failure, List<DoctorEntity>> r) => r.fold((_) {}, (List<DoctorEntity> v) {
            if (mounted) {
              setState(() => _doctors = v);
            }
          }),
        );
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Map<String, String> names = <String, String>{
      for (final DoctorEntity d in _doctors)
        if (d.id != widget.exceptId) d.id: d.displayName,
    };
    if (names.isEmpty) {
      return const SizedBox.shrink();
    }
    return AppSelect<String>(
      items: <String>['', ...names.keys],
      labelOf: (String id) => id.isEmpty ? DoctorPayStrings.assistedNone.tr() : (names[id] ?? id),
      value: widget.value ?? '',
      placeholder: DoctorPayStrings.assistedNone.tr(),
      label: DoctorPayStrings.assistedBy.tr(),
      help: DoctorPayStrings.assistedByHelp.tr(),
      onChanged: (String id) => widget.onChanged(id.isEmpty ? null : id),
    );
  }
}
