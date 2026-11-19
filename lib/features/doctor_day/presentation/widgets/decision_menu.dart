import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_decision.dart';
import 'package:synapse/features/doctor_day/domain/entities/affected_row.dart';
import 'package:synapse/features/doctor_day/presentation/manager/absence_cubit.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/decision_look.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';

/// The choices of one affected row, two taps at most (specs/011 ui-contract): a decided row offers
/// "Change choice"; an undecided one offers a substitute (the suggestion first, with "Accept"),
/// a new time ("Another doctor…" first), cancel, or send home for a patient here now.
Future<void> showDecisionMenu(
  BuildContext context, {
  required AbsenceCubit cubit,
  required AffectedRow row,
  required String written,
}) async {
  if (row.decision != null) {
    final bool change = await showAppConfirm(
      context,
      title: DoctorsStrings.absMenuTitle.tr(args: <String>[row.patientName]),
      body: decisionText(row.decision!, cubit.state.doctorNames, context.locale.languageCode),
      confirmLabel: DoctorsStrings.absChangeChoice.tr(),
      cancelLabel: CommonStrings.close.tr(),
    );
    if (change) {
      await cubit.undo(row);
    }
    return;
  }
  final RowChoice? choice = await showAppDialog<RowChoice>(
    context,
    builder: (BuildContext _) => _DecisionMenu(cubit: cubit, row: row),
  );
  if (choice != null) {
    await cubit.decide(row, choice, written: written);
  }
}

class _DecisionMenu extends StatefulWidget {
  const _DecisionMenu({required this.cubit, required this.row});

  final AbsenceCubit cubit;
  final AffectedRow row;

  @override
  State<_DecisionMenu> createState() => _DecisionMenuState();
}

class _DecisionMenuState extends State<_DecisionMenu> {
  late Future<RowOptions> _options = widget.cubit.optionsFor(widget.row);

  /// "Another doctor…" picked for the new time.
  String? _otherDoctor;

  Future<void> _pickDoctor() async {
    final List<DoctorEntity> doctors = <DoctorEntity>[
      for (final DoctorEntity d in widget.cubit.state.doctors)
        if (d.id != widget.row.ownerDoctorId) d,
    ];
    final DoctorEntity? d = await showAppDialog<DoctorEntity>(
      context,
      builder: (BuildContext c) => AppDialog(
        title: DoctorsStrings.absPickDoctor.tr(),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            for (final DoctorEntity x in doctors)
              AppListTile(
                key: ValueKey<String>('absence_pick_doctor_${x.id}'),
                title: x.displayName,
                onPressed: () => Navigator.of(c).pop(x),
              ),
          ],
        ),
        actions: <Widget>[
          AppButton(
            label: CommonStrings.cancel.tr(),
            variant: AppButtonVariant.ghost,
            onPressed: () => Navigator.of(c).pop(),
          ),
        ],
      ),
    );
    if (d != null && mounted) {
      setState(() {
        _otherDoctor = d.id;
        _options = widget.cubit.optionsFor(widget.row, doctorId: d.id);
      });
    }
  }

  void _pick(RowChoice c) => Navigator.of(context).pop(c);

  @override
  Widget build(BuildContext context) {
    final AffectedRow row = widget.row;
    return AppDialog(
      title: DoctorsStrings.absMenuTitle.tr(args: <String>[row.patientName]),
      body: FutureBuilder<RowOptions>(
        future: _options,
        builder: (BuildContext context, AsyncSnapshot<RowOptions> snap) {
          final RowOptions? o = snap.data;
          if (o == null) {
            return const SizedBox(height: AppSizes.s64, child: AppSkeleton());
          }
          return _MenuBody(
            row: row,
            options: o,
            otherDoctorName: _otherDoctor == null
                ? null
                : widget.cubit.state.doctorNames[_otherDoctor],
            onPick: _pick,
            onAnotherDoctor: _pickDoctor,
            otherDoctor: _otherDoctor,
          );
        },
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.close.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

class _MenuBody extends StatelessWidget {
  const _MenuBody({
    required this.row,
    required this.options,
    required this.onPick,
    required this.onAnotherDoctor,
    this.otherDoctor,
    this.otherDoctorName,
  });

  final AffectedRow row;
  final RowOptions options;
  final ValueChanged<RowChoice> onPick;
  final VoidCallback onAnotherDoctor;
  final String? otherDoctor;
  final String? otherDoctorName;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final String lang = context.locale.languageCode;
    final SubstituteOption? best = options.ranking.best;
    final bool here = row.hereNow || row.isWalkIn;
    TextStyle head() => context.type.subtitle.copyWith(color: c.textPrimary);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        Text(DoctorsStrings.absSubstituteSection.tr(), style: head()),
        if (options.ranking.options.isEmpty) Text(DoctorsStrings.absNoSubstitute.tr()),
        for (final SubstituteOption s in options.ranking.options)
          AppListTile(
            key: ValueKey<String>('absence_substitute_${s.doctorId}'),
            title: s.name,
            selected: s == best,
            subtitle: Wrap(
              spacing: AppSizes.s8,
              runSpacing: AppSizes.s4,
              children: <Widget>[
                if (s.suggested)
                  AppStatusChip(label: DoctorsStrings.absSuggested.tr(), tone: AppTone.primary),
                if (!s.onShift)
                  AppStatusChip(label: DoctorsStrings.absNotOnShift.tr(), tone: AppTone.warning),
                AppStatusChip(
                  label: DoctorsStrings.absLoad.tr(args: <String>['${s.load}']),
                  tone: AppTone.neutral,
                ),
                if (priceChangeText(options.oldPriceMinor, options.prices[s.doctorId], row.currency)
                    case final String price)
                  AppStatusChip(label: price, tone: AppTone.info),
              ],
            ),
            trailing: s == best
                ? AppButton(
                    key: const ValueKey<String>('absence_accept'),
                    label: DoctorsStrings.absAccept.tr(),
                    autofocus: true,
                    onPressed: () => onPick(RowChoice.substitute(s.doctorId)),
                  )
                : null,
            onPressed: () => onPick(RowChoice.substitute(s.doctorId)),
          ),
        if (!here) ...<Widget>[
          const SizedBox(height: AppSizes.s8),
          Text(
            otherDoctorName == null
                ? DoctorsStrings.absNewTimeSection.tr()
                : '${DoctorsStrings.absNewTimeSection.tr()} · $otherDoctorName',
            style: head(),
          ),
          Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            children: <Widget>[
              AppChip(
                key: const ValueKey<String>('absence_another_doctor'),
                label: DoctorsStrings.absAnotherDoctor.tr(),
                onPressed: onAnotherDoctor,
              ),
              for (int i = 0; i < options.places.length; i++)
                AppChip(
                  key: ValueKey<String>('absence_place_$i'),
                  label: placeText(options.places[i], lang),
                  onPressed: () => onPick(
                    RowChoice(
                      kind: AbsenceChoiceKind.newTime,
                      doctorId: otherDoctor,
                      place: options.places[i],
                    ),
                  ),
                ),
            ],
          ),
          if (options.places.isEmpty) Text(DoctorsStrings.absNoPlaces.tr()),
        ],
        const SizedBox(height: AppSizes.s8),
        Wrap(
          spacing: AppSizes.s8,
          children: <Widget>[
            if (!here)
              AppButton(
                key: const ValueKey<String>('absence_cancel_booking'),
                label: DoctorsStrings.absCancelBooking.tr(),
                variant: AppButtonVariant.danger,
                onPressed: () => onPick(const RowChoice.cancel()),
              ),
            if (row.hereNow)
              AppButton(
                key: const ValueKey<String>('absence_send_home'),
                label: DoctorsStrings.absSendHome.tr(),
                variant: AppButtonVariant.secondary,
                onPressed: () => onPick(const RowChoice.sendHome()),
              ),
          ],
        ),
      ],
    );
  }
}
