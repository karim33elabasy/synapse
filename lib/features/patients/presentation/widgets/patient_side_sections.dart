import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_value_text.dart';
import 'package:synapse/features/patients/domain/entities/patient_history_entry_entity.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/patients/presentation/manager/watch_patient_cubits.dart';

class PatientFamilySection extends StatelessWidget {
  const PatientFamilySection({super.key});

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return AppSection(
      title: PatientsStrings.profileFamily.tr(),
      icon: AppIcons.family,
      child: BlocBuilder<WatchFamilyCubit, StreamState<List<PatientSummaryEntity>>>(
        builder: (BuildContext context, StreamState<List<PatientSummaryEntity>> state) {
          final List<PatientSummaryEntity> members =
              state is SuccessStreamState<List<PatientSummaryEntity>>
              ? state.data
              : const <PatientSummaryEntity>[];
          if (members.isEmpty) {
            return Text(
              PatientsStrings.profileFamilyEmpty.tr(),
              style: context.type.body.copyWith(color: c.textMuted),
            );
          }
          return Column(
            children: <Widget>[
              for (final PatientSummaryEntity m in members)
                AppListTile(
                  key: ValueKey<String>('family_${m.id}'),
                  leading: AppAvatar(name: m.fullName, size: 32),
                  title: m.fullName,
                  subtitle: AppCodeText(
                    m.code,
                    style: context.type.caption.copyWith(color: c.textMuted),
                  ),
                  trailing: Icon(AppIcons.chevronEnd(context), size: 18, color: c.textMuted),
                  onPressed: () => context.go(AppRoutes.patient(m.id)),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// «اللي حصل»: the latest [_step] entries, then «عرض المزيد» adds [_step] more (review A item 13), so the
/// page does not grow with every change.
class PatientHistorySection extends StatefulWidget {
  const PatientHistorySection({super.key});

  @override
  State<PatientHistorySection> createState() => _PatientHistorySectionState();
}

class _PatientHistorySectionState extends State<PatientHistorySection> {
  static const int _step = 5;
  int _shown = _step;

  String _label(PatientHistoryType t) {
    switch (t) {
      case PatientHistoryType.registered:
        return PatientsStrings.historyRegistered.tr();
      case PatientHistoryType.detailsChanged:
        return PatientsStrings.historyChanged.tr();
      case PatientHistoryType.familyLinked:
        return PatientsStrings.historyFamily.tr();
      case PatientHistoryType.balanceReminded:
        return PatientsStrings.historyBalanceReminded.tr();
    }
  }

  /// What changed ("Name: Ahmd → Ahmed"; the National ID is named, never shown) and who changed it.
  List<String> _details(PatientHistoryEntryEntity e) {
    String value(String? v) =>
        v == null ? AppFormat.emptyValue : (v.length > 40 ? '${v.substring(0, 40)}…' : v);
    return <String>[
      if (e.type == PatientHistoryType.detailsChanged)
        for (final PatientFieldChange c in e.changes)
          c.field == 'national_id'
              ? PatientsStrings.historyField(c.field).tr()
              : '${PatientsStrings.historyField(c.field).tr()}: ${value(c.from)} → ${value(c.to)}',
      if (e.actorName != null) PatientsStrings.historyBy.tr(args: <String>[e.actorName!]),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return AppSection(
      title: PatientsStrings.profileHistory.tr(),
      icon: AppIcons.history,
      child: BlocBuilder<WatchHistoryCubit, StreamState<List<PatientHistoryEntryEntity>>>(
        builder: (BuildContext context, StreamState<List<PatientHistoryEntryEntity>> state) {
          final List<PatientHistoryEntryEntity> entries =
              state is SuccessStreamState<List<PatientHistoryEntryEntity>>
              ? state.data
              : const <PatientHistoryEntryEntity>[];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (final PatientHistoryEntryEntity e in entries.take(_shown))
                Padding(
                  padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s12),
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: e.type == PatientHistoryType.registered
                              ? c.success
                              : c.borderControl,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: AppSizes.s12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              _label(e.type),
                              style: context.type.body.copyWith(color: c.textPrimary),
                            ),
                            for (final String line in _details(e))
                              Text(line, style: context.type.caption.copyWith(color: c.textMuted)),
                          ],
                        ),
                      ),
                      AppDateText(
                        e.occurredAt,
                        withTime: true,
                        style: context.type.caption.copyWith(color: c.textMuted),
                      ),
                    ],
                  ),
                ),
              if (entries.length > _shown)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: AppButton(
                    key: const ValueKey<String>('profile_history_more'),
                    label: PatientsStrings.timelineMore.tr(),
                    variant: AppButtonVariant.ghost,
                    onPressed: () => setState(() => _shown += _step),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
