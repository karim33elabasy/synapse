import 'dart:async';

import 'package:dartz/dartz.dart' show Either;
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/doctor_pay_strings.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/features/doctor_pay/domain/pay_links.dart';

/// "For patient / service" on a Lab expense (specs/015 T028): one of the patients' services of the
/// last [days] days. The bill's cost is then taken off that service's doctor share on the bill's
/// day, with the bill beside it on the statement.
class LinkedLineField extends StatefulWidget {
  const LinkedLineField({
    required this.watch,
    required this.today,
    required this.value,
    required this.onChanged,
    this.days = 90,
    super.key,
  });

  final WatchLinkableLinesUsecase watch;
  final DateTime today;
  final String? value;
  final ValueChanged<String?> onChanged;
  final int days;

  @override
  State<LinkedLineField> createState() => _LinkedLineFieldState();
}

class _LinkedLineFieldState extends State<LinkedLineField> {
  StreamSubscription<Either<Failure, List<LinkableLine>>>? _sub;
  List<LinkableLine> _lines = const <LinkableLine>[];

  @override
  void initState() {
    super.initState();
    final DateTime from = widget.today.subtract(Duration(days: widget.days));
    final String since =
        '${from.year.toString().padLeft(4, '0')}-${from.month.toString().padLeft(2, '0')}-'
        '${from.day.toString().padLeft(2, '0')}';
    _sub = widget
        .watch(params: since)
        .listen(
          (Either<Failure, List<LinkableLine>> r) => r.fold((_) {}, (List<LinkableLine> v) {
            if (mounted) {
              setState(() => _lines = v);
            }
          }),
        );
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    super.dispose();
  }

  static String _label(LinkableLine l) => <String>[
    if (l.patientName.isNotEmpty) l.patientName,
    l.serviceName,
    if (l.doctorName.isNotEmpty) l.doctorName,
    l.issuedOn,
  ].join(' · ');

  @override
  Widget build(BuildContext context) {
    final Map<String, LinkableLine> byId = <String, LinkableLine>{
      for (final LinkableLine l in _lines) l.lineId: l,
    };
    return AppSelect<String>(
      key: const ValueKey<String>('expense_form_linked_line'),
      items: <String>['', ...byId.keys],
      labelOf: (String id) =>
          id.isEmpty ? DoctorPayStrings.linkNone.tr() : (byId[id] == null ? id : _label(byId[id]!)),
      value: widget.value ?? '',
      placeholder: DoctorPayStrings.linkNone.tr(),
      label: DoctorPayStrings.linkLabel.tr(),
      help: DoctorPayStrings.linkHelp.tr(),
      onChanged: (String id) => widget.onChanged(id.isEmpty ? null : id),
    );
  }
}
