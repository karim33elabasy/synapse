import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/catalog_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_money.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_table.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/catalog/domain/entities/department_entity.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/presentation/bulk_change_sheet.dart';
import 'package:synapse/features/catalog/presentation/choose_specialties_screen.dart';
import 'package:synapse/features/catalog/presentation/manager/bulk_change_cubit.dart';
import 'package:synapse/features/catalog/presentation/manager/catalog_list_cubit.dart';
import 'package:synapse/features/catalog/presentation/manager/choose_specialties_cubit.dart';
import 'package:synapse/features/catalog/presentation/manager/service_detail_cubit.dart';
import 'package:synapse/features/catalog/presentation/service_detail_sheet.dart';

/// Settings > Services and prices. Anyone who may see the clinic sees the list; the edits come with
/// their stories. A clinic with no services yet starts from its specialties, here, in place.
class CatalogScreen extends StatelessWidget {
  const CatalogScreen({
    required this.createChooseCubit,
    required this.canManage,
    required this.createBulkCubit,
    required this.createDetailCubit,
    super.key,
  });

  final ChooseSpecialtiesCubit Function() createChooseCubit;

  /// catalog.manage: the price actions and the edit in the detail sheet are shown only then.
  final bool canManage;
  final BulkChangeCubit Function() createBulkCubit;
  final ServiceDetailCubit Function(String itemId) createDetailCubit;

  @override
  Widget build(BuildContext context) {
    final String lang = context.locale.languageCode;
    return BlocBuilder<CatalogListCubit, CatalogListState>(
      builder: (BuildContext context, CatalogListState state) {
        final bool firstRun =
            state.loaded && state.unfiltered && state.services.isEmpty && state.departments.isEmpty;
        return Column(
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
              primaryAction: canManage && !firstRun
                  ? Row(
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
                          onPressed: () => context.go(AppRoutes.priceEntry),
                        ),
                      ],
                    )
                  : null,
            ),
            if (firstRun)
              Expanded(
                child: SingleChildScrollView(
                  child: BlocProvider<ChooseSpecialtiesCubit>(
                    create: (_) => createChooseCubit()..load(),
                    child: ChooseSpecialtiesScreen(
                      languageCode: lang,
                      onDone: () => context.read<CatalogListCubit>().watch(),
                    ),
                  ),
                ),
              )
            else ...<Widget>[
              _FilterBar(state: state, lang: lang),
              const SizedBox(height: AppSizes.s12),
              Expanded(
                child: _ServiceTable(
                  state: state,
                  lang: lang,
                  canManage: canManage,
                  createDetailCubit: createDetailCubit,
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({required this.state, required this.lang});

  final CatalogListState state;
  final String lang;

  @override
  Widget build(BuildContext context) {
    final CatalogListCubit cubit = context.read<CatalogListCubit>();
    return Wrap(
      spacing: AppSizes.s8,
      runSpacing: AppSizes.s8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        SizedBox(
          width: 280,
          child: AppTextField(
            key: const ValueKey<String>('catalog_search'),
            kind: AppTextFieldKind.search,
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
          AppChip(
            key: ValueKey<String>('filter_${d.id}'),
            label: d.displayName(lang),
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
      ],
    );
  }
}

class _ServiceTable extends StatelessWidget {
  const _ServiceTable({
    required this.state,
    required this.lang,
    required this.canManage,
    required this.createDetailCubit,
  });

  final CatalogListState state;
  final String lang;
  final bool canManage;
  final ServiceDetailCubit Function(String itemId) createDetailCubit;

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
