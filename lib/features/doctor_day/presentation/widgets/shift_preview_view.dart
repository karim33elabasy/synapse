import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/features/doctor_day/domain/entities/affected_row.dart';
import 'package:synapse/features/doctor_day/domain/entities/shift_change.dart';
import 'package:synapse/features/doctors/presentation/widgets/period_dialog.dart' show clockText;

/// Who the late start or early end touches, before saving (review B item 4): the bookings that move later
/// in order («4 هيتأخروا بالترتيب، أول واحد 7:00 بدل 6:00»), the ones after the doctor leaves (a decision each),
/// the period patients told the new start, and the patients already waiting.
class ShiftPreviewView extends StatelessWidget {
  const ShiftPreviewView({required this.preview, super.key});

  final ShiftPreview preview;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final TextStyle body = context.type.body.copyWith(color: c.textPrimary);
    final TextStyle small = context.type.caption.copyWith(color: c.textSecondary);
    String line(AffectedRow r) =>
        r.startsMin == null ? r.patientName : '${clockText(r.startsMin!)} · ${r.patientName}';
    final bool nothing =
        preview.listed.isEmpty &&
        preview.startsLater.isEmpty &&
        preview.moved.isEmpty &&
        preview.waiting.isEmpty;
    return Column(
      key: const ValueKey<String>('shift_change_preview'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s4,
      children: <Widget>[
        Text(DoctorsStrings.shiftPreviewTitle.tr(), style: context.type.bodyStrong),
        if (nothing) Text(DoctorsStrings.shiftPreviewNone.tr(), style: small),
        if (preview.moved.isNotEmpty) ...<Widget>[
          Text(
            DoctorsStrings.shiftPreviewMoved.tr(
              args: <String>[
                '${preview.moved.length}',
                clockText(preview.moved.first.$2),
                clockText(preview.moved.first.$1.startsMin ?? preview.moved.first.$2),
              ],
            ),
            key: const ValueKey<String>('shift_change_preview_moved'),
            style: body,
          ),
          for (final (AffectedRow r, int to) in preview.moved)
            Text(
              DoctorsStrings.shiftPreviewMovedRow.tr(
                args: <String>[r.patientName, clockText(r.startsMin ?? to), clockText(to)],
              ),
              style: small,
            ),
        ],
        if (preview.listed.isNotEmpty) ...<Widget>[
          Text(
            DoctorsStrings.shiftPreviewListed.tr(args: <String>['${preview.listed.length}']),
            key: const ValueKey<String>('shift_change_preview_listed'),
            style: body.copyWith(color: c.warning),
          ),
          for (final AffectedRow r in preview.listed) Text(line(r), style: small),
        ],
        if (preview.startsLater.isNotEmpty) ...<Widget>[
          Text(
            DoctorsStrings.shiftPreviewLater.tr(args: <String>['${preview.startsLater.length}']),
            style: body,
          ),
          for (final AffectedRow r in preview.startsLater) Text(line(r), style: small),
        ],
        if (preview.waiting.isNotEmpty) ...<Widget>[
          Text(
            DoctorsStrings.shiftPreviewWaiting.tr(args: <String>['${preview.waiting.length}']),
            key: const ValueKey<String>('shift_change_preview_waiting'),
            style: body,
          ),
          for (final AffectedRow r in preview.waiting) Text(r.patientName, style: small),
        ],
      ],
    );
  }
}
