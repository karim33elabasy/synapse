import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/alerts/domain/alert_entity.dart';
import 'package:synapse/core/alerts/manager/alerts_cubit.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/error_strings.dart';
import 'package:synapse/core/strings/gallery_strings.dart';
import 'package:synapse/core/strings/shell_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/dev_tools.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_table.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/dev_gallery/presentation/manager/sample_data_cubit.dart';
import 'package:synapse/features/dev_gallery/presentation/sections/gallery_section.dart';

/// Cards, table, dialogs, toasts, banners, states and the test tools.
class SurfaceSections extends StatelessWidget {
  const SurfaceSections({super.key});

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final List<(String, String)> rows = <(String, String)>[
      ('منى علي', 'LOC-A-000004'),
      ('Mohamed Ahmed', 'LOC-A-000003'),
      ('فاطمة الزهراء', 'LOC-A-000002'),
    ];
    return Column(
      children: <Widget>[
        GallerySection(
          title: GalleryStrings.cards.tr(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              AppCard(
                child: AppListTile(
                  leading: AppAvatar(name: rows.first.$1),
                  title: rows.first.$1,
                ),
              ),
              const SizedBox(height: AppSizes.s16),
              SizedBox(
                height: 200,
                child: AppTable<(String, String)>(
                  items: rows,
                  idOf: ((String, String) r) => r.$2,
                  highlightedId: rows[1].$2,
                  onOpen: (_) {},
                  columns: <AppTableColumn<(String, String)>>[
                    AppTableColumn<(String, String)>(
                      label: GalleryStrings.sampleName.tr(),
                      flex: 2,
                      cell: (_, (String, String) r) => Text(r.$1),
                    ),
                    AppTableColumn<(String, String)>(
                      label: '#',
                      endAligned: true,
                      cell: (_, (String, String) r) => Text(r.$2),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        GallerySection(
          title: GalleryStrings.feedback.tr(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Wrap(
                spacing: AppSizes.s12,
                runSpacing: AppSizes.s12,
                children: <Widget>[
                  AppButton(
                    label: GalleryStrings.showToast.tr(),
                    variant: AppButtonVariant.secondary,
                    onPressed: () => AppToast.show(
                      context,
                      message: GalleryStrings.toastSuccess.tr(),
                      actionLabel: ErrorStrings.tryAgain.tr(),
                      onAction: () {},
                    ),
                  ),
                  AppButton(
                    label: GalleryStrings.toastError.tr(),
                    variant: AppButtonVariant.secondary,
                    onPressed: () => AppToast.show(
                      context,
                      message: GalleryStrings.toastError.tr(),
                      tone: AppTone.danger,
                    ),
                  ),
                  AppButton(
                    label: GalleryStrings.showDialog.tr(),
                    variant: AppButtonVariant.secondary,
                    onPressed: () => showAppConfirm(
                      context,
                      title: GalleryStrings.dialogTitle.tr(),
                      body: GalleryStrings.dialogBody.tr(),
                      confirmLabel: ErrorStrings.tryAgain.tr(),
                      cancelLabel: ShellStrings.comingSoonBack.tr(),
                    ),
                  ),
                  AppButton(
                    label: GalleryStrings.showSheet.tr(),
                    variant: AppButtonVariant.secondary,
                    onPressed: () => showAppSideSheet<void>(
                      context,
                      builder: (BuildContext sheet) => AppSideSheet(
                        title: GalleryStrings.sheetTitle.tr(),
                        closeTooltip: GalleryStrings.sheetTitle.tr(),
                        onCloseRequested: () => Navigator.of(sheet).pop(),
                        child: Text(GalleryStrings.dialogBody.tr()),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSizes.s16),
              AppBanner(
                message: GalleryStrings.errorTitle.tr(),
                icon: AppIcons.warning,
                fg: c.warning,
                bg: c.warningSoft,
              ),
              const SizedBox(height: AppSizes.s8),
              AppBanner(
                message: GalleryStrings.dialogBody.tr(),
                icon: AppIcons.info,
                fg: c.info,
                bg: c.infoSoft,
              ),
              const SizedBox(height: AppSizes.s16),
              SizedBox(
                height: 220,
                child: AppEmptyState(
                  icon: AppIcons.emptyPatients,
                  title: GalleryStrings.emptyTitle.tr(),
                  body: GalleryStrings.dialogBody.tr(),
                  action: AppButton(label: GalleryStrings.showToast.tr(), onPressed: () {}),
                ),
              ),
              SizedBox(
                height: 240,
                child: AppErrorState(
                  message: GalleryStrings.errorTitle.tr(),
                  retryLabel: ErrorStrings.tryAgain.tr(),
                  onRetry: () {},
                ),
              ),
              const AppSkeleton(rows: 3),
            ],
          ),
        ),
        GallerySection(
          title: GalleryStrings.tools.tr(),
          child: BlocConsumer<SampleDataCubit, SampleDataState>(
            listener: (BuildContext context, SampleDataState s) {
              if (s is LoadedSampleDataState) {
                AppToast.show(
                  context,
                  message: GalleryStrings.samplesLoaded.tr(
                    namedArgs: <String, String>{'count': '${s.count}'},
                  ),
                );
              } else if (s is ClearedSampleDataState) {
                AppToast.show(
                  context,
                  message: GalleryStrings.samplesCleared.tr(
                    namedArgs: <String, String>{'count': '${s.count}'},
                  ),
                  tone: AppTone.info,
                );
              } else if (s is FilledClinicState) {
                final String made = GalleryStrings.clinicFilled.counted(
                  s.result.services,
                  args: <String>[
                    '${s.result.services}',
                    '${s.result.doctors}',
                    '${s.result.patients}',
                    '${s.result.bookings}',
                    '${s.result.tickets}',
                  ],
                );
                final String money = s.result.visits == 0
                    ? ''
                    : '\n${GalleryStrings.clinicFilledMoney.counted(s.result.visits, args: <String>['${s.result.visits}', '${s.result.invoices}', '${s.result.payments}', '${s.result.diagnoses}', '${s.result.transfers}'])}';
                AppToast.show(context, message: '$made$money', tone: AppTone.success);
              } else if (s is FailureSampleDataState) {
                AppToast.show(context, message: s.failure.messageKey.tr(), tone: AppTone.danger);
              }
            },
            builder: (BuildContext context, SampleDataState s) {
              final bool working = s is WorkingSampleDataState;
              return Wrap(
                spacing: AppSizes.s12,
                runSpacing: AppSizes.s12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  if (DevTools.enabled &&
                      context.read<SampleDataCubit>().fillUsecase != null) ...<Widget>[
                    AppButton(
                      key: const ValueKey<String>('gallery_fill_clinic'),
                      label: GalleryStrings.fillClinic.tr(),
                      icon: AppIcons.add,
                      isLoading: working,
                      onPressed: working
                          ? null
                          : () => context.read<SampleDataCubit>().fillClinic(),
                    ),
                    SizedBox(
                      width: 420,
                      child: Text(GalleryStrings.fillClinicHint.tr(), style: context.type.caption),
                    ),
                  ],
                  if (DevTools.enabled) ...<Widget>[
                    AppButton(
                      key: const ValueKey<String>('gallery_load_samples'),
                      label: working
                          ? GalleryStrings.samplesWorking.tr()
                          : GalleryStrings.loadSamples.tr(),
                      isLoading: working,
                      onPressed: () => context.read<SampleDataCubit>().load(20000),
                    ),
                    AppButton(
                      key: const ValueKey<String>('gallery_clear_samples'),
                      label: GalleryStrings.clearSamples.tr(),
                      variant: AppButtonVariant.secondary,
                      onPressed: working ? null : () => context.read<SampleDataCubit>().clear(),
                    ),
                  ],
                  AppButton(
                    key: const ValueKey<String>('gallery_send_alert'),
                    label: GalleryStrings.sendAlert.tr(),
                    variant: AppButtonVariant.secondary,
                    icon: AppIcons.bell,
                    onPressed: () {
                      final AlertsCubit alerts = context.read<AlertsCubit>();
                      AppToast.show(
                        context,
                        message: GalleryStrings.alertScheduled.tr(),
                        tone: AppTone.info,
                      );
                      Future<void>.delayed(const Duration(seconds: 3), () {
                        alerts.raise(
                          AlertEntity(
                            id: 'test-${DateTime.now().microsecondsSinceEpoch}',
                            titleKey: ShellStrings.alertsTestTitle,
                            bodyKey: ShellStrings.alertsTestBody,
                            createdAt: DateTime.now().toUtc(),
                          ),
                        );
                      });
                    },
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}
