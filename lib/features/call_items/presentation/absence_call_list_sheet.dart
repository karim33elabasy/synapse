import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/strings/task_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/call_items/domain/call_grouping.dart';
import 'package:synapse/features/call_items/domain/call_item.dart';
import 'package:synapse/features/call_items/presentation/call_item_text.dart';
import 'package:synapse/features/call_items/presentation/manager/absence_calls_cubit.dart';
import 'package:synapse/features/call_items/presentation/widgets/call_group_tile.dart';

/// Opens the call list of an absence over the screen (specs/011 US3, ui-contract "Call list").
Future<void> showAbsenceCallList(
  BuildContext context, {
  required CallListActions actions,
  required String absenceId,
  required String doctorName,
}) => showAppSideSheet<void>(
  context,
  width: AppSizes.sheetWide,
  builder: (BuildContext sheet) => BlocProvider<AbsenceCallsCubit>(
    create: (_) => AbsenceCallsCubit(actions: actions, absenceId: absenceId)..watch(),
    child: AbsenceCallListSheet(
      doctorName: doctorName,
      onClose: () => Navigator.of(sheet).pop(),
    ),
  ),
);

/// One row per patient with what to say, the new price and the outcomes. Live on every PC.
class AbsenceCallListSheet extends StatelessWidget {
  const AbsenceCallListSheet({required this.doctorName, required this.onClose, super.key});

  final String doctorName;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return BlocConsumer<AbsenceCallsCubit, AbsenceCallsState>(
      listenWhen: (AbsenceCallsState a, AbsenceCallsState b) =>
          a.saved != b.saved || (b.actionFailure != null && a.actionFailure != b.actionFailure),
      listener: (BuildContext context, AbsenceCallsState s) {
        if (s.actionFailure != null) {
          AppToast.show(context, message: s.actionFailure!.messageKey.tr(), tone: AppTone.danger);
          context.read<AbsenceCallsCubit>().shown();
        } else {
          AppToast.show(context, message: TaskStrings.callSaved.tr(), tone: AppTone.success);
        }
      },
      builder: (BuildContext context, AbsenceCallsState s) {
        final AbsenceCallsCubit cubit = context.read<AbsenceCallsCubit>();
        final CallWords words = callWords(context, currency: s.currency);
        final bool canWork = cubit.actions.canWork;
        return AppSideSheet(
          key: const ValueKey<String>('absence_call_list_sheet'),
          title: TaskStrings.callListTitle.tr(args: <String>[doctorName]),
          closeTooltip: CommonStrings.close.tr(),
          onCloseRequested: onClose,
          footer: AppButton(
            key: const ValueKey<String>('absence_call_list_done'),
            label: DoctorsStrings.dayDone.tr(),
            size: AppButtonSize.lg,
            expand: true,
            onPressed: onClose,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.s12,
            children: <Widget>[
              if (s.loading)
                const AppSkeleton()
              else if (s.groups.isEmpty)
                AppEmptyState(icon: AppIcons.phone, title: TaskStrings.callListEmpty.tr())
              else ...<Widget>[
                Row(
                  spacing: AppSizes.s8,
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        TaskStrings.callListHint.tr(),
                        style: context.type.body.copyWith(color: c.textSecondary),
                      ),
                    ),
                    AppStatusChip(
                      key: const ValueKey<String>('absence_call_list_count'),
                      label: '${s.toCall}',
                      tone: s.toCall == 0 ? AppTone.success : AppTone.warning,
                    ),
                  ],
                ),
                for (final CallGroup g in s.groups)
                  CallGroupTile(
                    key: ValueKey<String>('call_group_tile_${g.key}'),
                    group: g,
                    words: words,
                    busy: s.busyKey == g.key,
                    whatsapp: s.whatsapp != null,
                    onMark: canWork ? (CallMark m) => cubit.mark(g, m) : null,
                  ),
              ],
            ],
          ),
        );
      },
    );
  }
}
