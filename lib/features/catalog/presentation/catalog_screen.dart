import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/booking_strings.dart';
import 'package:synapse/core/strings/catalog_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_money.dart';
import 'package:synapse/core/widgets/app_money_field.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/catalog/domain/entities/department_entity.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/domain/params/manage_params.dart';
import 'package:synapse/features/catalog/presentation/bulk_change_sheet.dart';
import 'package:synapse/features/catalog/presentation/choose_specialties_screen.dart';
import 'package:synapse/features/catalog/presentation/diagnoses_dialog.dart';
import 'package:synapse/features/catalog/presentation/manager/bulk_change_cubit.dart';
import 'package:synapse/features/catalog/presentation/manager/catalog_list_cubit.dart';
import 'package:synapse/features/catalog/presentation/manager/choose_specialties_cubit.dart';
import 'package:synapse/features/catalog/presentation/manager/manage_catalog_cubit.dart';
import 'package:synapse/features/catalog/presentation/manager/price_entry_cubit.dart';
import 'package:synapse/features/catalog/presentation/manager/service_detail_cubit.dart';
import 'package:synapse/features/catalog/presentation/service_detail_sheet.dart';
import 'package:synapse/features/catalog/presentation/service_sheet.dart';
import 'package:synapse/features/catalog/presentation/specialty_follow_up_dialog.dart';

/// Settings > Services and prices: the clinic's specialties on the start side, the services of the
/// chosen one on the other, each with its length and a price typed straight into the row. A clinic
/// with nothing yet chooses between a ready list and adding its own specialty.
class CatalogScreen extends StatefulWidget {
  const CatalogScreen({
    required this.createChooseCubit,
    required this.canManage,
    required this.createBulkCubit,
    required this.createDetailCubit,
    required this.createManageCubit,
    required this.member,
    this.createPriceCubit,
    this.diagnoses,
    super.key,
  });

  final ChooseSpecialtiesCubit Function() createChooseCubit;

  /// catalog.manage: the edit actions are shown only then.
  final bool canManage;
  final BulkChangeCubit Function() createBulkCubit;
  final ServiceDetailCubit Function(String itemId) createDetailCubit;
  final ManageCatalogCubit Function() createManageCubit;

  /// Gives the clinic currency and saves a typed price. Without it prices are shown, not edited.
  final PriceEntryCubit Function()? createPriceCubit;
  final CurrentMember? member;

  /// The diagnosis list (slice 006). Null hides the button.
  final DiagnosesPort? diagnoses;

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  bool _choosing = false;
  PriceEntryCubit? _prices;

  @override
  void initState() {
    super.initState();
    if (widget.canManage && widget.createPriceCubit != null) {
      _prices = widget.createPriceCubit!()..watch();
    }
  }

  @override
  void dispose() {
    unawaited(_prices?.close());
    super.dispose();
  }

  CurrencyCode? get _currency => _prices?.state.currency;

  Future<void> _savePrice(ServiceEntity s, Money price) async {
    final PriceEntryCubit? p = _prices;
    if (p == null) {
      return;
    }
    await p.save(s, price);
    if (!mounted) {
      return;
    }
    final Failure? f = p.state.failure;
    AppToast.show(
      context,
      message: f == null ? CatalogStrings.priceSaved.tr() : f.messageKey.tr(),
      tone: f == null ? AppTone.success : AppTone.danger,
    );
  }

  Future<void> _newService(CatalogListState state, {String? departmentId}) {
    return showServiceSheet(
      context,
      departments: state.activeDepartments,
      languageCode: context.locale.languageCode,
      member: widget.member,
      createCubit: widget.createManageCubit,
      departmentId: departmentId ?? state.departmentId,
      currency: _currency,
      savePrice: _prices == null ? null : (String id, Money price) => _prices!.saveItem(id, price),
      departmentsLive: _liveDepartments(),
    );
  }

  /// The list's specialties as they change, for the service form's picker.
  Stream<List<DepartmentEntity>> _liveDepartments() => context
      .read<CatalogListCubit>()
      .stream
      .map((CatalogListState s) => s.activeDepartments)
      .distinct();

  Future<void> _newSpecialty() async {
    final DepartmentEntity? added = await showSpecialtyDialog(
      context,
      member: widget.member,
      createCubit: widget.createManageCubit,
      languageCode: context.locale.languageCode,
      currency: _currency,
    );
    if (added != null && mounted) {
      context.read<CatalogListCubit>().filterDepartment(added.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CatalogListCubit, CatalogListState>(
      builder: (BuildContext context, CatalogListState state) {
        final bool firstRun =
            state.loaded && state.unfiltered && state.services.isEmpty && state.departments.isEmpty;
        return CallbackShortcuts(
          bindings: <ShortcutActivator, VoidCallback>{
            if (widget.canManage && !firstRun)
              const SingleActivator(LogicalKeyboardKey.keyN, control: true): () =>
                  unawaited(_newService(state)),
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              AppPageHeader(
                leading: AppIconButton(
                  key: const ValueKey<String>('back_to_settings'),
                  icon: AppIcons.back(context),
                  tooltip: CommonStrings.back.tr(),
                  onPressed: () => _choosing
                      ? setState(() => _choosing = false)
                      : context.go(AppRoutes.settings),
                ),
                title: CatalogStrings.title.tr(),
                primaryAction: _choosing
                    ? null
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: AppSizes.s8,
                        children: <Widget>[
                          AppButton(
                            key: const ValueKey<String>('catalog_what_price'),
                            label: CatalogStrings.whatPriceOpen.tr(),
                            variant: AppButtonVariant.ghost,
                            onPressed: () => context.go(AppRoutes.whatPrice),
                          ),
                          if (widget.canManage && widget.diagnoses != null)
                            AppButton(
                              key: const ValueKey<String>('catalog_diagnoses'),
                              label: CatalogStrings.diagOpen.tr(),
                              variant: AppButtonVariant.ghost,
                              onPressed: () => showDiagnosesDialog(context, widget.diagnoses!),
                            ),
                          if (widget.canManage && !firstRun)
                            AppButton(
                              key: const ValueKey<String>('catalog_bulk'),
                              label: CatalogStrings.bulkOpen.tr(),
                              variant: AppButtonVariant.secondary,
                              onPressed: () => showBulkChangeSheet(
                                context,
                                createCubit: () =>
                                    widget.createBulkCubit()..setServices(state.services),
                                currency: _currency,
                              ),
                            ),
                        ],
                      ),
              ),
              Expanded(child: _body(context, state, firstRun)),
            ],
          ),
        );
      },
    );
  }

  Widget _body(BuildContext context, CatalogListState state, bool firstRun) {
    if (!state.loaded) {
      return const AppSkeleton(rows: 4);
    }
    if (_choosing) {
      return BlocProvider<ChooseSpecialtiesCubit>(
        create: (_) => widget.createChooseCubit()..load(),
        child: ChooseSpecialtiesScreen(
          languageCode: context.locale.languageCode,
          onDone: () {
            setState(() => _choosing = false);
            context.read<CatalogListCubit>().watch();
          },
        ),
      );
    }
    if (firstRun) {
      return _Setup(
        canManage: widget.canManage,
        onReady: () => setState(() => _choosing = true),
        onOwn: () => unawaited(_newSpecialty()),
      );
    }
    final bool wide = MediaQuery.sizeOf(context).width >= AppSizes.bpDesktop;
    final Widget specialties = _SpecialtyPane(
      state: state,
      canManage: widget.canManage,
      onAdd: () => unawaited(_newSpecialty()),
      onReady: () => setState(() => _choosing = true),
    );
    final Widget services = _ServicesPane(
      state: state,
      canManage: widget.canManage,
      member: widget.member,
      currency: _currency,
      createManageCubit: widget.createManageCubit,
      createDetailCubit: widget.createDetailCubit,
      onAdd: () => unawaited(_newService(state)),
      onEdit: (ServiceEntity s) => showServiceSheet(
        context,
        departments: state.activeDepartments,
        languageCode: context.locale.languageCode,
        member: widget.member,
        createCubit: widget.createManageCubit,
        existing: s,
        currency: _currency,
        departmentsLive: _liveDepartments(),
      ),
      onPrice: _prices == null ? null : _savePrice,
    );
    if (!wide) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(height: 220, child: specialties),
          const SizedBox(height: AppSizes.s12),
          Expanded(child: services),
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(width: 280, child: specialties),
        const SizedBox(width: AppSizes.s16),
        Expanded(child: services),
      ],
    );
  }
}

/// First run: a ready list, or the clinic's own specialty.
class _Setup extends StatelessWidget {
  const _Setup({required this.canManage, required this.onReady, required this.onOwn});

  final bool canManage;
  final VoidCallback onReady;
  final VoidCallback onOwn;

  @override
  Widget build(BuildContext context) {
    return AppEmptyState(
      icon: AppIcons.doctors,
      title: CatalogStrings.setupTitle.tr(),
      body: CatalogStrings.setupBody.tr(),
      action: canManage
          ? Wrap(
              spacing: AppSizes.s12,
              runSpacing: AppSizes.s12,
              alignment: WrapAlignment.center,
              children: <Widget>[
                AppButton(
                  key: const ValueKey<String>('setup_ready'),
                  label: CatalogStrings.setupReady.tr(),
                  onPressed: onReady,
                ),
                AppButton(
                  key: const ValueKey<String>('setup_own'),
                  label: CatalogStrings.setupOwn.tr(),
                  variant: AppButtonVariant.secondary,
                  onPressed: onOwn,
                ),
              ],
            )
          : null,
    );
  }
}

/// The specialties, "All services" and "Needs a price".
class _SpecialtyPane extends StatelessWidget {
  const _SpecialtyPane({
    required this.state,
    required this.canManage,
    required this.onAdd,
    required this.onReady,
  });

  final CatalogListState state;
  final bool canManage;
  final VoidCallback onAdd;
  final VoidCallback onReady;

  static Color _hue(int index) => AppColors.departmentHues[index % AppColors.departmentHues.length];

  @override
  Widget build(BuildContext context) {
    final CatalogListCubit cubit = context.read<CatalogListCubit>();
    final String lang = context.locale.languageCode;
    final List<DepartmentEntity> shown = state.departments
        .where((DepartmentEntity d) => d.isActive || state.includeInactive)
        .toList();
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(CatalogStrings.specialtiesHeading.tr(), style: context.type.subtitle),
              ),
              if (canManage)
                AppIconButton(
                  key: const ValueKey<String>('specialty_add'),
                  icon: AppIcons.add,
                  tooltip: CatalogStrings.addSpecialtyShort.tr(),
                  onPressed: onAdd,
                ),
            ],
          ),
          const SizedBox(height: AppSizes.s8),
          Expanded(
            child: ListView(
              children: <Widget>[
                AppListTile(
                  key: const ValueKey<String>('filter_all'),
                  title: CatalogStrings.allServices.tr(),
                  selected: state.departmentId == null && !state.onlyNeedingPrice,
                  onPressed: () {
                    if (state.onlyNeedingPrice) {
                      cubit.toggleNeedingPrice();
                    }
                    cubit.filterDepartment(null);
                  },
                ),
                if (state.needingPrice > 0)
                  AppListTile(
                    key: const ValueKey<String>('filter_needs_price'),
                    title: CatalogStrings.needsPriceList.tr(),
                    selected: state.onlyNeedingPrice,
                    leading: const Icon(AppIcons.warning, size: 16),
                    trailing: AppStatusChip(label: '${state.needingPrice}', tone: AppTone.warning),
                    onPressed: () {
                      cubit.filterDepartment(null);
                      if (!state.onlyNeedingPrice) {
                        cubit.toggleNeedingPrice();
                      }
                    },
                  ),
                for (final DepartmentEntity d in shown)
                  AppListTile(
                    key: ValueKey<String>('filter_${d.id}'),
                    title: d.isActive
                        ? d.displayName(lang)
                        : CatalogStrings.specialtyOff.tr(args: <String>[d.displayName(lang)]),
                    selected: state.departmentId == d.id && !state.onlyNeedingPrice,
                    leading: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(color: _hue(d.colorIndex), shape: BoxShape.circle),
                    ),
                    onPressed: () {
                      if (state.onlyNeedingPrice) {
                        cubit.toggleNeedingPrice();
                      }
                      cubit.filterDepartment(d.id);
                    },
                  ),
              ],
            ),
          ),
          AppCheckbox(
            key: const ValueKey<String>('show_turned_off'),
            value: state.includeInactive,
            label: CatalogStrings.showTurnedOff.tr(),
            help: CatalogStrings.infoShowOff.tr(),
            onChanged: (bool _) => cubit.toggleInactive(),
          ),
          if (canManage)
            AppButton(
              key: const ValueKey<String>('catalog_from_ready'),
              label: CatalogStrings.fromReadyList.tr(),
              variant: AppButtonVariant.ghost,
              onPressed: onReady,
            ),
        ],
      ),
    );
  }
}

/// The services of the chosen specialty (or all), each row with its price.
class _ServicesPane extends StatelessWidget {
  const _ServicesPane({
    required this.state,
    required this.canManage,
    required this.member,
    required this.currency,
    required this.createManageCubit,
    required this.createDetailCubit,
    required this.onAdd,
    required this.onEdit,
    required this.onPrice,
  });

  final CatalogListState state;
  final bool canManage;
  final CurrentMember? member;
  final CurrencyCode? currency;
  final ManageCatalogCubit Function() createManageCubit;
  final ServiceDetailCubit Function(String itemId) createDetailCubit;
  final VoidCallback onAdd;
  final void Function(ServiceEntity s) onEdit;
  final Future<void> Function(ServiceEntity s, Money price)? onPrice;

  DepartmentEntity? get _selected {
    for (final DepartmentEntity d in state.departments) {
      if (d.id == state.departmentId) {
        return d;
      }
    }
    return null;
  }

  Future<void> _setActive(BuildContext context, DepartmentEntity d, bool active) async {
    final ManageCatalogCubit cubit = createManageCubit();
    await cubit.setDepartmentActive(SetActiveParams(id: d.id, active: active, member: member));
    if (context.mounted) {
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
        AppToast.show(
          context,
          message: (active ? CatalogStrings.turnOnSpecialty : CatalogStrings.turnOffSpecialty).tr(),
          tone: AppTone.success,
        );
      }
    }
    await cubit.close();
  }

  @override
  Widget build(BuildContext context) {
    final String lang = context.locale.languageCode;
    final CatalogListCubit cubit = context.read<CatalogListCubit>();
    final DepartmentEntity? d = _selected;
    final String title = state.onlyNeedingPrice
        ? CatalogStrings.needsPriceList.tr()
        : d?.displayName(lang) ?? CatalogStrings.allServices.tr();
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text(title, style: context.type.title),
              if (canManage && d != null) ...<Widget>[
                AppButton(
                  key: const ValueKey<String>('specialty_rename'),
                  label: CatalogStrings.renameSpecialty.tr(),
                  variant: AppButtonVariant.ghost,
                  onPressed: () => showSpecialtyDialog(
                    context,
                    member: member,
                    createCubit: createManageCubit,
                    languageCode: lang,
                    existing: d,
                    currency: currency,
                    consultPrice: state.services
                        .where(
                          (ServiceEntity s) =>
                              s.departmentId == d.id && s.serviceType == ServiceType.consultation,
                        )
                        .firstOrNull
                        ?.clinicPrice,
                  ),
                ),
                AppButton(
                  key: const ValueKey<String>('specialty_follow_up'),
                  label: BookingStrings.fuSpecialtyButton.tr(),
                  variant: AppButtonVariant.ghost,
                  onPressed: () => showSpecialtyFollowUpDialog(
                    context,
                    department: d,
                    member: member,
                    createCubit: createManageCubit,
                    languageCode: lang,
                    services: state.services,
                    currency: currency,
                    onPrice: onPrice,
                  ),
                ),
                AppButton(
                  key: const ValueKey<String>('specialty_toggle'),
                  label:
                      (d.isActive
                              ? CatalogStrings.turnOffSpecialty
                              : CatalogStrings.turnOnSpecialty)
                          .tr(),
                  variant: AppButtonVariant.ghost,
                  onPressed: () => unawaited(_setActive(context, d, !d.isActive)),
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSizes.s12),
          Row(
            spacing: AppSizes.s12,
            children: <Widget>[
              Expanded(
                child: AppTextField(
                  key: const ValueKey<String>('catalog_search'),
                  kind: AppTextFieldKind.search,
                  hint: CatalogStrings.searchHint.tr(),
                  onChanged: cubit.search,
                ),
              ),
              if (canManage)
                AppButton(
                  key: const ValueKey<String>('catalog_new_service'),
                  label: CatalogStrings.addServiceHere.tr(),
                  icon: AppIcons.add,
                  shortcutHint: 'Ctrl N',
                  onPressed: onAdd,
                ),
            ],
          ),
          const SizedBox(height: AppSizes.s12),
          Expanded(child: _list(context, lang)),
        ],
      ),
    );
  }

  Widget _list(BuildContext context, String lang) {
    if (state.failure != null) {
      return AppEmptyState(icon: AppIcons.warning, title: state.failure!.messageKey.tr());
    }
    if (state.services.isEmpty) {
      final bool filtered = state.query.isNotEmpty || state.onlyNeedingPrice;
      return AppEmptyState(
        icon: AppIcons.search,
        title: (filtered ? CatalogStrings.noSearchResults : CatalogStrings.noServicesHere).tr(),
        body: filtered ? null : CatalogStrings.noServicesHint.tr(),
        action: canManage && !filtered
            ? AppButton(
                key: const ValueKey<String>('empty_add_service'),
                label: CatalogStrings.addServiceHere.tr(),
                icon: AppIcons.add,
                onPressed: onAdd,
              )
            : null,
      );
    }
    return ListView.separated(
      itemCount: state.services.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSizes.s8),
      itemBuilder: (BuildContext context, int i) =>
          _row(context, state.services[i], lang, showSpecialty: state.departmentId == null),
    );
  }

  Widget _row(BuildContext context, ServiceEntity s, String lang, {required bool showSpecialty}) {
    final AppColors c = context.colors;
    final String sub = <String>[
      if (showSpecialty) ?s.departmentName,
      CatalogStrings.minutes.tr(args: <String>['${s.durationMin}']),
    ].join(' · ');
    return Container(
      key: ValueKey<String>('service_row_${s.id}'),
      padding: const EdgeInsets.all(AppSizes.s12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppSizes.rMd),
        border: Border.all(color: s.needsPrice && s.isActive ? c.warning : c.border),
      ),
      child: Row(
        spacing: AppSizes.s12,
        children: <Widget>[
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  s.displayName(lang),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.bodyStrong,
                ),
                Text(sub, style: context.type.caption.copyWith(color: c.textMuted)),
              ],
            ),
          ),
          SizedBox(width: 200, child: _price(context, s)),
          if (canManage)
            AppIconButton(
              key: ValueKey<String>('service_edit_${s.id}'),
              icon: AppIcons.edit,
              tooltip: CatalogStrings.saveService.tr(),
              onPressed: () => onEdit(s),
            ),
          AppIconButton(
            key: ValueKey<String>('service_open_${s.id}'),
            icon: AppIcons.chevronEnd(context),
            tooltip: CatalogStrings.openDetails.tr(),
            onPressed: () => showServiceDetailSheet(
              context,
              service: s,
              canManage: canManage,
              createCubit: createDetailCubit,
            ),
          ),
        ],
      ),
    );
  }

  Widget _price(BuildContext context, ServiceEntity s) {
    if (!s.isActive) {
      return AppStatusChip(label: CatalogStrings.turnOff.tr());
    }
    final CurrencyCode? cur = currency;
    if (canManage && cur != null && onPrice != null) {
      return AppMoneyField(
        key: ValueKey<String>('price_${s.id}_${s.clinicPrice?.minor}'),
        currency: cur,
        initial: s.clinicPrice,
        onSubmitted: (Money? m) {
          if (m != null && m != s.clinicPrice) {
            unawaited(onPrice!(s, m));
          }
        },
      );
    }
    if (s.needsPrice) {
      return AppStatusChip(label: CatalogStrings.priceNeeds.tr(), tone: AppTone.warning);
    }
    if (s.isFree) {
      return Text(CatalogStrings.priceFree.tr(), style: context.type.body);
    }
    return AppMoney(s.clinicPrice!);
  }
}

/// A message with one Back button.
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
