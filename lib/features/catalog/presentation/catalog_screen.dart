import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/catalog_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_money.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_table.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/catalog/domain/entities/department_entity.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/domain/params/manage_params.dart';
import 'package:synapse/features/catalog/presentation/bulk_change_sheet.dart';
import 'package:synapse/features/catalog/presentation/choose_specialties_screen.dart';
import 'package:synapse/features/catalog/presentation/manager/bulk_change_cubit.dart';
import 'package:synapse/features/catalog/presentation/manager/catalog_list_cubit.dart';
import 'package:synapse/features/catalog/presentation/manager/choose_specialties_cubit.dart';
import 'package:synapse/features/catalog/presentation/manager/manage_catalog_cubit.dart';
import 'package:synapse/features/catalog/presentation/manager/service_detail_cubit.dart';
import 'package:synapse/features/catalog/presentation/service_detail_sheet.dart';
import 'package:synapse/features/catalog/presentation/service_sheet.dart';

/// Settings > Services and prices. Everyone who may see the clinic sees the list; the edits need
/// catalog.manage. A clinic with no services yet starts from its specialties, here, in place.
class CatalogScreen extends StatelessWidget {
  const CatalogScreen({
    required this.createChooseCubit,
    required this.canManage,
    required this.createBulkCubit,
    required this.createDetailCubit,
    required this.createManageCubit,
    required this.member,
    super.key,
  });

  final ChooseSpecialtiesCubit Function() createChooseCubit;

  /// catalog.manage: the edit actions are shown only then.
  final bool canManage;
  final BulkChangeCubit Function() createBulkCubit;
  final ServiceDetailCubit Function(String itemId) createDetailCubit;
  final ManageCatalogCubit Function() createManageCubit;
  final CurrentMember? member;

  @override
  Widget build(BuildContext context) {
    final String lang = context.locale.languageCode;
    return BlocBuilder<CatalogListCubit, CatalogListState>(
      builder: (BuildContext context, CatalogListState state) {
        final bool firstRun =
            state.loaded && state.unfiltered && state.services.isEmpty && state.departments.isEmpty;
        return CallbackShortcuts(
          bindings: <ShortcutActivator, VoidCallback>{
            if (canManage && !firstRun)
              const SingleActivator(LogicalKeyboardKey.keyN, control: true): () => unawaited(
                showServiceSheet(
                  context,
                  departments: state.activeDepartments,
                  languageCode: lang,
                  member: member,
                  createCubit: createManageCubit,
                ),
              ),
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              AppPageHeader(
                leading: AppIconButton(
                  key: const ValueKey<String>('back_to_settings'),
                  icon: AppIcons.back(context),
                  tooltip: CommonStrings.back.tr(),
                  onPressed: () => context.go(AppRoutes.settings),
                ),
                title: CatalogStrings.title.tr(),
                primaryAction: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    AppButton(
                      key: const ValueKey<String>('catalog_what_price'),
                      label: CatalogStrings.whatPriceOpen.tr(),
                      variant: AppButtonVariant.ghost,
                      onPressed: () => context.go(AppRoutes.whatPrice),
                    ),
                    if (canManage && !firstRun)
                      _HeaderActions(
                        state: state,
                        lang: lang,
                        member: member,
                        createBulkCubit: createBulkCubit,
                        createManageCubit: createManageCubit,
                      ),
                  ],
                ),
              ),
              if (firstRun)
                // The choose screen scrolls its own list; a scroll view here would give it an
                // unbounded height and break its Expanded body (the app froze on first run).
                Expanded(
                  child: BlocProvider<ChooseSpecialtiesCubit>(
                    create: (_) => createChooseCubit()..load(),
                    child: ChooseSpecialtiesScreen(
                      languageCode: lang,
                      onDone: () => context.read<CatalogListCubit>().watch(),
                    ),
                  ),
                )
              else ...<Widget>[
                _FilterBar(
                  state: state,
                  lang: lang,
                  canManage: canManage,
                  member: member,
                  createManageCubit: createManageCubit,
                ),
                const SizedBox(height: AppSizes.s12),
                Expanded(
                  child: _ServiceTable(
                    state: state,
                    lang: lang,
                    canManage: canManage,
                    createDetailCubit: createDetailCubit,
                    member: member,
                    createManageCubit: createManageCubit,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _HeaderActions extends StatelessWidget {
  const _HeaderActions({
    required this.state,
    required this.lang,
    required this.member,
    required this.createBulkCubit,
    required this.createManageCubit,
  });

  final CatalogListState state;
  final String lang;
  final CurrentMember? member;
  final BulkChangeCubit Function() createBulkCubit;
  final ManageCatalogCubit Function() createManageCubit;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        AppButton(
          key: const ValueKey<String>('catalog_bulk'),
          label: CatalogStrings.bulkOpen.tr(),
          variant: AppButtonVariant.secondary,
          onPressed: () => showBulkChangeSheet(
            context,
            createCubit: () => createBulkCubit()..setServices(state.services),
          ),
        ),
        const SizedBox(width: AppSizes.s8),
        AppButton(
          key: const ValueKey<String>('catalog_enter_prices'),
          label: CatalogStrings.priceEntryOpen.tr(),
          variant: AppButtonVariant.secondary,
          onPressed: () => context.go(AppRoutes.priceEntry),
        ),
        const SizedBox(width: AppSizes.s8),
        AppButton(
          key: const ValueKey<String>('catalog_new_service'),
          label: CatalogStrings.newService.tr(),
          icon: AppIcons.add,
          shortcutHint: 'Ctrl N',
          onPressed: () => showServiceSheet(
            context,
            departments: state.activeDepartments,
            languageCode: lang,
            member: member,
            createCubit: createManageCubit,
          ),
        ),
      ],
    );
  }
}

class _FilterBar extends StatefulWidget {
  const _FilterBar({
    required this.state,
    required this.lang,
    required this.canManage,
    required this.member,
    required this.createManageCubit,
  });

  final CatalogListState state;
  final String lang;
  final bool canManage;
  final CurrentMember? member;
  final ManageCatalogCubit Function() createManageCubit;

  @override
  State<_FilterBar> createState() => _FilterBarState();
}

class _FilterBarState extends State<_FilterBar> {
  final FocusNode _search = FocusNode();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _turnOffSpecialty(DepartmentEntity d) async {
    final ManageCatalogCubit cubit = widget.createManageCubit();
    await cubit.setDepartmentActive(
      SetActiveParams(id: d.id, active: false, member: widget.member),
    );
    if (!mounted) {
      await cubit.close();
      return;
    }
    final DependencyFailure? blocked = cubit.state.dependency;
    if (blocked != null) {
      await showAppDialog(
        context,
        title: CatalogStrings.turnOffBlockedTitle.tr(),
        body: CatalogStrings.stillInUse.tr(
          args: <String>['${blocked.activeDoctors}', '${blocked.activeServices}'],
        ),
      );
    } else if (cubit.state.savedId != null) {
      context.read<CatalogListCubit>().filterDepartment(null);
      AppToast.show(context, message: CatalogStrings.turnOffSpecialty.tr(), tone: AppTone.success);
    }
    await cubit.close();
  }

  Future<void> _turnOnSpecialty(DepartmentEntity d) async {
    final ManageCatalogCubit cubit = widget.createManageCubit();
    await cubit.setDepartmentActive(SetActiveParams(id: d.id, active: true, member: widget.member));
    if (mounted && cubit.state.savedId != null) {
      AppToast.show(context, message: CatalogStrings.turnOnSpecialty.tr(), tone: AppTone.success);
    }
    await cubit.close();
  }

  @override
  Widget build(BuildContext context) {
    final CatalogListCubit cubit = context.read<CatalogListCubit>();
    final CatalogListState state = widget.state;
    DepartmentEntity? selected;
    for (final DepartmentEntity d in state.departments) {
      if (d.id == state.departmentId) {
        selected = d;
      }
    }
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.keyF, control: true): () => _search.requestFocus(),
      },
      child: Wrap(
        spacing: AppSizes.s8,
        runSpacing: AppSizes.s8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          SizedBox(
            width: 280,
            child: AppTextField(
              key: const ValueKey<String>('catalog_search'),
              kind: AppTextFieldKind.search,
              focusNode: _search,
              hint: CatalogStrings.searchHint.tr(),
              onChanged: cubit.search,
            ),
          ),
          AppChip(
            key: const ValueKey<String>('filter_all'),
            label: CatalogStrings.allSpecialties.tr(),
            selected: state.departmentId == null,
            onPressed: () => cubit.filterDepartment(null),
          ),
          for (final DepartmentEntity d in state.departments)
            if (d.isActive || state.includeInactive || state.departmentId == d.id)
              AppChip(
                key: ValueKey<String>('filter_${d.id}'),
                label: d.isActive
                    ? d.displayName(widget.lang)
                    : CatalogStrings.specialtyOff.tr(args: <String>[d.displayName(widget.lang)]),
                selected: state.departmentId == d.id,
                onPressed: () => cubit.filterDepartment(d.id),
              ),
          AppChip(
            key: const ValueKey<String>('filter_needs_price'),
            label: CatalogStrings.needsPriceChip.tr(args: <String>['${state.needingPrice}']),
            icon: AppIcons.warning,
            selected: state.onlyNeedingPrice,
            onPressed: cubit.toggleNeedingPrice,
          ),
          AppCheckbox(
            key: const ValueKey<String>('show_turned_off'),
            value: state.includeInactive,
            label: CatalogStrings.showTurnedOff.tr(),
            onChanged: (bool _) => cubit.toggleInactive(),
          ),
          if (widget.canManage && selected != null && selected.isActive)
            AppButton(
              key: const ValueKey<String>('turn_off_specialty'),
              label: CatalogStrings.turnOffSpecialty.tr(),
              variant: AppButtonVariant.ghost,
              onPressed: () => unawaited(_turnOffSpecialty(selected!)),
            ),
          if (widget.canManage && selected != null && !selected.isActive)
            AppButton(
              key: const ValueKey<String>('turn_on_specialty'),
              label: CatalogStrings.turnOnSpecialty.tr(),
              variant: AppButtonVariant.secondary,
              onPressed: () => unawaited(_turnOnSpecialty(selected!)),
            ),
        ],
      ),
    );
  }
}

/// A plain-words dialog with one button to close it.
Future<void> showAppDialog(BuildContext context, {required String title, required String body}) {
  return showDialog<void>(
    context: context,
    barrierColor: context.colors.scrim,
    builder: (BuildContext dialogContext) => AppDialog(
      title: title,
      body: Text(body),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.back.tr(),
          onPressed: () => Navigator.of(dialogContext).pop(),
        ),
      ],
    ),
  );
}

class _ServiceTable extends StatelessWidget {
  const _ServiceTable({
    required this.state,
    required this.lang,
    required this.canManage,
    required this.createDetailCubit,
    required this.member,
    required this.createManageCubit,
  });

  final CatalogListState state;
  final String lang;
  final bool canManage;
  final ServiceDetailCubit Function(String itemId) createDetailCubit;
  final CurrentMember? member;
  final ManageCatalogCubit Function() createManageCubit;

  static Color _hue(BuildContext context, int index) =>
      AppColors.departmentHues[index % AppColors.departmentHues.length];

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    if (state.failure != null) {
      return AppEmptyState(icon: AppIcons.warning, title: state.failure!.messageKey.tr());
    }
    if (state.services.isEmpty && state.loaded) {
      return AppEmptyState(
        icon: AppIcons.search,
        title: state.unfiltered
            ? CatalogStrings.emptyTitle.tr()
            : CatalogStrings.noSearchResults.tr(),
        body: state.unfiltered ? CatalogStrings.emptyBody.tr() : null,
      );
    }
    return AppTable<ServiceEntity>(
      key: const ValueKey<String>('catalog_table'),
      items: state.services,
      idOf: (ServiceEntity s) => s.id,
      onOpen: (ServiceEntity s) => showServiceDetailSheet(
        context,
        service: s,
        canManage: canManage,
        createCubit: createDetailCubit,
      ),
      columns: <AppTableColumn<ServiceEntity>>[
        AppTableColumn<ServiceEntity>(
          label: CatalogStrings.columnName.tr(),
          flex: 3,
          cell: (BuildContext context, ServiceEntity s) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                s.displayName(lang),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.bodyStrong.copyWith(color: c.textPrimary),
              ),
              Text(
                s.nameI18n.entries
                    .where((MapEntry<String, String> e) => e.key != lang)
                    .map((MapEntry<String, String> e) => e.value)
                    .join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.caption.copyWith(color: c.textMuted),
              ),
            ],
          ),
        ),
        AppTableColumn<ServiceEntity>(
          label: CatalogStrings.columnSpecialty.tr(),
          flex: 2,
          cell: (BuildContext context, ServiceEntity s) => Row(
            children: <Widget>[
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: _hue(context, s.departmentColorIndex),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: AppSizes.s8),
              Flexible(
                child: Text(
                  s.departmentName ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.body.copyWith(color: c.textSecondary),
                ),
              ),
            ],
          ),
        ),
        AppTableColumn<ServiceEntity>(
          label: CatalogStrings.columnMinutes.tr(),
          endAligned: true,
          cell: (BuildContext context, ServiceEntity s) => Text(
            CatalogStrings.minutes.tr(args: <String>['${s.durationMin}']),
            style: context.type.numeric(context.type.body).copyWith(color: c.textSecondary),
          ),
        ),
        AppTableColumn<ServiceEntity>(
          label: CatalogStrings.columnPrice.tr(),
          endAligned: true,
          flex: 2,
          cell: (BuildContext context, ServiceEntity s) {
            if (!s.isActive) {
              return AppStatusChip(label: CatalogStrings.turnOff.tr(), tone: AppTone.neutral);
            }
            if (s.needsPrice) {
              return AppStatusChip(
                label: CatalogStrings.priceNeeds.tr(),
                tone: AppTone.warning,
                icon: AppIcons.warning,
              );
            }
            if (s.isFree) {
              return Text(
                CatalogStrings.priceFree.tr(),
                style: context.type.body.copyWith(color: c.textSecondary),
              );
            }
            return AppMoney(s.clinicPrice!);
          },
        ),
      ],
    );
  }
}
