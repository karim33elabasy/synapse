import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/strings/shell_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/search_normalizer.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_search_overlay.dart';
import 'package:synapse/core/widgets/app_value_text.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/patients/presentation/manager/watch_patients_cubit.dart';

/// Opens the global search (Ctrl+K). [cubitFactory] comes from the route.
Future<void> showGlobalSearch(
  BuildContext context, {
  required WatchPatientsCubit Function() cubitFactory,
}) {
  final GoRouter router = GoRouter.of(context);
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: context.colors.scrim,
    transitionDuration: const Duration(milliseconds: 120),
    pageBuilder: (BuildContext dialogContext, _, _) {
      return BlocProvider<WatchPatientsCubit>(
        create: (_) => cubitFactory()..watch(),
        child: _GlobalSearchView(router: router),
      );
    },
  );
}

class _GlobalSearchView extends StatelessWidget {
  const _GlobalSearchView({required this.router});

  final GoRouter router;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<WatchPatientsCubit, WatchPatientsState>(
      builder: (BuildContext context, WatchPatientsState state) {
        final List<PatientSummaryEntity> patients = state is SuccessWatchPatientsState
            ? state.patients.take(8).toList()
            : const <PatientSummaryEntity>[];
        final String query = context.read<WatchPatientsCubit>().query;
        return AppSearchOverlay(
          placeholder: ShellStrings.searchPlaceholder.tr(),
          emptyText: query.isEmpty ? null : PatientsStrings.searchNoResults.tr(),
          items: <SearchOverlayItem>[
            for (final PatientSummaryEntity p in patients)
              SearchOverlayItem(
                id: p.id,
                title: p.fullName,
                icon: AppIcons.user,
                subtitle: Row(
                  children: <Widget>[
                    AppCodeText(
                      p.code,
                      style: context.type.caption.copyWith(color: context.colors.textMuted),
                    ),
                    const SizedBox(width: 12),
                    AppPhoneText(
                      p.phone,
                      style: context.type.caption.copyWith(color: context.colors.textMuted),
                    ),
                  ],
                ),
              ),
          ],
          actionItem: SearchOverlayItem(
            id: 'new',
            title: query.isEmpty
                ? PatientsStrings.newPatient.tr()
                : PatientsStrings.searchRegisterTyped.tr(
                    namedArgs: <String, String>{'text': query},
                  ),
            icon: AppIcons.add,
          ),
          onQuery: context.read<WatchPatientsCubit>().search,
          onClose: () => Navigator.of(context).pop(),
          onSelect: (SearchOverlayItem item) {
            Navigator.of(context).pop();
            if (item.id == 'new') {
              final bool phone = RegExp('^[0-9٠-٩+ ]+\$').hasMatch(query);
              final String q = SearchNormalizer.westernDigits(query);
              router.go(
                Uri(
                  path: AppRoutes.patientsNew,
                  queryParameters: <String, String>{
                    if (query.isNotEmpty) (phone ? 'phone' : 'name'): phone ? q : query,
                  },
                ).toString(),
              );
            } else {
              router.go(AppRoutes.patient(item.id));
            }
          },
        );
      },
    );
  }
}
