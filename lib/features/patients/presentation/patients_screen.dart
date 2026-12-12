import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/error_strings.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/strings/sync_strings.dart';
import 'package:synapse/core/sync/domain/entities/sync_status_entity.dart';
import 'package:synapse/core/sync/manager/sync_status_cubit.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/patient_query.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_money.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_table.dart';
import 'package:synapse/core/widgets/app_temperature_chip.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/core/widgets/app_value_text.dart';
import 'package:synapse/features/automation/domain/entities/flow_editor_data.dart';
import 'package:synapse/features/automation/presentation/entry/enter_many_button.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_codes.dart';
import 'package:synapse/features/inbox/presentation/widgets/inbox_labels.dart';
import 'package:synapse/features/patients/domain/entities/patient_filter.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/patients/domain/entities/person_stage.dart';
import 'package:synapse/features/patients/presentation/manager/follow_up_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/patient_views_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/watch_patients_cubit.dart';
import 'package:synapse/features/patients/presentation/patients_factory.dart';
import 'package:synapse/features/patients/presentation/widgets/duplicates_sheet.dart';
import 'package:synapse/features/patients/presentation/widgets/follow_up_row.dart';
import 'package:synapse/features/patients/presentation/widgets/patient_filter_bar.dart';
import 'package:synapse/features/patients/presentation/widgets/patient_filter_labels.dart';
import 'package:synapse/features/patients/presentation/widgets/patient_filter_sheet.dart';
import 'package:synapse/features/patients/presentation/widgets/person_stage_chip.dart';
import 'package:synapse/features/patients/presentation/widgets/register_patient_sheet.dart';

/// A request to open the register sheet, optionally with text carried over from a search.
class RegisterRequest {
  const RegisterRequest({this.name, this.phone});

  final String? name;
  final String? phone;
}

/// The patient list: search, the recent or matching patients, and "New patient".
class PatientsScreen extends StatefulWidget {
  const PatientsScreen({this.registerRequest, this.canMerge = false, super.key});

  /// Set when the screen was opened to register (F2, or "register what I typed").
  final RegisterRequest? registerRequest;

  /// `patients.merge`: the possible-duplicates list offers "Merge…".
  final bool canMerge;

  @override
  State<PatientsScreen> createState() => _PatientsScreenState();
}

class _PatientsScreenState extends State<PatientsScreen> {
  final TextEditingController _search = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  final FocusNode _tableFocus = FocusNode();
  String? _highlightedId;
  bool _sheetOpen = false;

  /// Saved views and filter choices; absent where the list cannot filter (tests, older routes).
  PatientViewsCubit? _views;

  @override
  void initState() {
    super.initState();
    context.read<WatchPatientsCubit>().watch();
    _views = _maybeViews(context);
    if (_views != null && context.read<WatchPatientsCubit>().canFilter) {
      _views!
        ..start()
        ..loadOptions();
    } else {
      _views = null;
    }
    _handleRequest();
  }

  static PatientViewsCubit? _maybeViews(BuildContext context) {
    try {
      return context.read<PatientViewsCubit>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  Future<void> _openFilters() async {
    final PatientViewsCubit? views = _views;
    if (views == null) {
      return;
    }
    final WatchPatientsCubit cubit = context.read<WatchPatientsCubit>();
    final PatientFilterChoice? choice = await showPatientFilterSheet(
      context,
      current: cubit.filter,
      views: views,
    );
    if (choice != null && mounted) {
      cubit.applyFilter(choice.filter, sort: choice.sort);
    }
  }

  @override
  void didUpdateWidget(PatientsScreen old) {
    super.didUpdateWidget(old);
    if (widget.registerRequest != null && !identical(widget.registerRequest, old.registerRequest)) {
      _handleRequest();
    }
  }

  void _handleRequest() {
    final RegisterRequest? request = widget.registerRequest;
    if (request == null) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _openRegister(name: request.name, phone: request.phone);
      }
    });
  }

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    _tableFocus.dispose();
    super.dispose();
  }

  Future<void> _openRegister({String? name, String? phone}) async {
    if (_sheetOpen) {
      return;
    }
    _sheetOpen = true;
    final GoRouter router = GoRouter.of(context);
    final RegisterSheetResult? result = await showRegisterPatientSheet(
      context,
      factory: context.read<PatientsFactory>(),
      initialName: name,
      initialPhone: phone,
    );
    _sheetOpen = false;
    if (!mounted) {
      return;
    }
    // The address goes back to the plain list, so F2 can open the sheet again.
    if (widget.registerRequest != null) {
      router.go(AppRoutes.patients);
    }
    if (result == null) {
      return;
    }
    if (result.existingPatientId != null) {
      router.go(AppRoutes.patient(result.existingPatientId!));
      return;
    }
    final String id = result.patient!.id;
    _search.clear();
    context.read<WatchPatientsCubit>().watch();
    setState(() => _highlightedId = id);
    AppToast.show(
      context,
      message: PatientsStrings.registeredToast.tr(
        namedArgs: <String, String>{'name': result.patient!.fullName, 'code': result.patient!.code},
      ),
      actionLabel: PatientsStrings.open.tr(),
      onAction: () => router.go(AppRoutes.patient(id)),
    );
  }

  void _registerTyped(String text) {
    final PatientQuery q = PatientQuery.of(text);
    _openRegister(name: q.name, phone: q.phone);
  }

  List<AppTableColumn<PatientSummaryEntity>> _columns(
    BuildContext context,
    SuccessWatchPatientsState state,
  ) {
    final AppColors c = context.colors;
    final bool showLastVisit = state.sort == PatientSort.lastVisit || state.lastVisits.isNotEmpty;
    final bool showBalance = state.sort == PatientSort.balance || state.balances.isNotEmpty;
    // Only once someone has a temperature worth showing ("Not yet" is everyone's start).
    final bool showTemperature =
        state.sort == PatientSort.hottest ||
        state.patients.any((PatientSummaryEntity p) => _temperature(p.temperature) != null);
    final CurrencyCode currency = CurrencyCode.of(_views?.state.options?.currency ?? 'EGP');
    final DateTime now = context.read<ClockService>().now();
    return <AppTableColumn<PatientSummaryEntity>>[
      AppTableColumn<PatientSummaryEntity>(
        label: PatientsStrings.colName.tr(),
        flex: 4,
        cell: (BuildContext context, PatientSummaryEntity p) => Row(
          children: <Widget>[
            AppAvatar(name: p.fullName, size: 28),
            const SizedBox(width: AppSizes.s12),
            Expanded(
              child: Tooltip(
                message: p.fullName,
                waitDuration: const Duration(milliseconds: 800),
                child: Text(
                  p.fullName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.bodyStrong.copyWith(color: c.textPrimary),
                ),
              ),
            ),
            // The stage, unless it is the plain "patient" (most rows): a list of green chips says nothing.
            if (p.stage != PersonStage.patient) ...<Widget>[
              const SizedBox(width: AppSizes.s8),
              PersonStageChip(stage: p.stage),
            ],
            if (p.phoneRelation == PhoneRelation.unknown) ...<Widget>[
              const SizedBox(width: AppSizes.s8),
              AppStatusChip(
                label: PatientsStrings.askBadge.tr(),
                tone: AppTone.warning,
                icon: AppIcons.phone,
              ),
            ],
          ],
        ),
      ),
      AppTableColumn<PatientSummaryEntity>(
        label: PatientsStrings.colCode.tr(),
        flex: 2,
        cell: (_, PatientSummaryEntity p) => AppCodeText(p.code),
      ),
      AppTableColumn<PatientSummaryEntity>(
        label: PatientsStrings.colPhone.tr(),
        flex: 2,
        cell: (_, PatientSummaryEntity p) => AppPhoneText(p.phone),
      ),
      if (showTemperature)
        AppTableColumn<PatientSummaryEntity>(
          label: InboxStrings.termsTemperature.tr(),
          flex: 2,
          cell: (BuildContext context, PatientSummaryEntity p) {
            final AppTemperature? t = _temperature(p.temperature);
            return t == null
                ? Text(AppFormat.emptyValue, style: context.type.body.copyWith(color: c.textMuted))
                : Align(alignment: AlignmentDirectional.centerStart, child: AppTemperatureChip(t));
          },
        ),
      AppTableColumn<PatientSummaryEntity>(
        label: PatientsStrings.colAge.tr(),
        cell: (BuildContext context, PatientSummaryEntity p) {
          if (p.birthDate == null) {
            return Text(
              AppFormat.emptyValue,
              style: context.type.body.copyWith(color: c.textMuted),
            );
          }
          final int years =
              now.year -
              p.birthDate!.year -
              ((now.month < p.birthDate!.month ||
                      (now.month == p.birthDate!.month && now.day < p.birthDate!.day))
                  ? 1
                  : 0);
          return Text(
            PatientsStrings.ageYears.tr(args: <String>['$years']),
            style: context.type.body.copyWith(color: c.textSecondary),
          );
        },
      ),
      if (showLastVisit)
        AppTableColumn<PatientSummaryEntity>(
          label: PatientsStrings.colLastVisit.tr(),
          flex: 2,
          cell: (BuildContext context, PatientSummaryEntity p) {
            final DateTime? at = state.lastVisits[p.id];
            return at == null
                ? Text(AppFormat.emptyValue, style: context.type.body.copyWith(color: c.textMuted))
                : AppDateText(at);
          },
        ),
      if (showBalance)
        AppTableColumn<PatientSummaryEntity>(
          label: PatientsStrings.colBalance.tr(),
          flex: 2,
          endAligned: true,
          cell: (BuildContext context, PatientSummaryEntity p) {
            final int minor = state.balances[p.id] ?? 0;
            return FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerEnd,
              child: AppMoney(
                Money(minor, currency),
                style: context.type.body.copyWith(color: toneColors(c, balanceTone(minor)).fg),
              ),
            );
          },
        ),
      if (!showLastVisit || !showBalance)
        AppTableColumn<PatientSummaryEntity>(
          label: PatientsStrings.colChanged.tr(),
          flex: 2,
          cell: (_, PatientSummaryEntity p) => AppDateText(p.updatedAt, withTime: true),
        ),
    ];
  }

  Widget _table(BuildContext context, SuccessWatchPatientsState state) {
    return AppTable<PatientSummaryEntity>(
      columns: _columns(context, state),
      items: state.patients,
      idOf: (PatientSummaryEntity p) => p.id,
      highlightedId: _highlightedId,
      focusNode: _tableFocus,
      onOpen: (PatientSummaryEntity p) => context.go(AppRoutes.patient(p.id)),
    );
  }

  /// The chip for a stored temperature; null for "Not yet" and unknown values.
  static AppTemperature? _temperature(String? value) {
    final InboxTemperature? t = InboxTemperature.fromValue(value);
    return t == null || t == InboxTemperature.notYet ? null : InboxLabels.temperature(t);
  }

  /// The search box first; then, where the list can filter, "Filters" and the order.
  Widget _toolbar(BuildContext context) {
    final WatchPatientsCubit cubit = context.read<WatchPatientsCubit>();
    final Widget search = AppTextField(
      key: const ValueKey<String>('patients_search'),
      controller: _search,
      focusNode: _searchFocus,
      kind: AppTextFieldKind.search,
      placeholder: PatientsStrings.searchPlaceholder.tr(),
      textInputAction: TextInputAction.search,
      onChanged: cubit.search,
      onSubmitted: (_) => _tableFocus.requestFocus(),
    );
    if (_views == null) {
      return Align(
        alignment: AlignmentDirectional.centerStart,
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520), child: search),
      );
    }
    return BlocBuilder<WatchPatientsCubit, WatchPatientsState>(
      buildWhen: (WatchPatientsState a, WatchPatientsState b) =>
          b is SuccessWatchPatientsState &&
          (a is! SuccessWatchPatientsState || a.filter != b.filter || a.sort != b.sort),
      builder: (BuildContext context, WatchPatientsState state) {
        final PatientFilter filter = cubit.filter;
        final PatientSort sort = cubit.sort;
        final int count = filter.activeCount;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Wrap(
              spacing: AppSizes.s12,
              runSpacing: AppSizes.s12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520), child: search),
                AppButton(
                  key: const ValueKey<String>('patients_filters'),
                  label: count == 0
                      ? PatientsStrings.filtersButton.tr()
                      : PatientsStrings.filtersButtonCount.tr(args: <String>['$count']),
                  icon: AppIcons.filter,
                  variant: count == 0 ? AppButtonVariant.secondary : AppButtonVariant.soft,
                  onPressed: _openFilters,
                ),
                SizedBox(
                  width: 240,
                  child: AppSelect<PatientSort>(
                    key: const ValueKey<String>('patients_sort'),
                    items: PatientSort.values,
                    labelOf: (PatientSort s) => PatientsStrings.chipLabelValue.tr(
                      args: <String>[PatientsStrings.sortLabel.tr(), patientSortKey(s).tr()],
                    ),
                    value: sort,
                    label: PatientsStrings.sortLabel.tr(),
                    placeholder: PatientsStrings.sortLabel.tr(),
                    onChanged: cubit.setSort,
                  ),
                ),
                DuplicatesButton(
                  factory: context.read<PatientsFactory>(),
                  canMerge: widget.canMerge,
                ),
              ],
            ),
            SavedViewsRow(filter: filter, sort: sort),
            if (context.read<PatientsFactory>().createFollowUpCubit
                case final FollowUpCubit Function() create)
              FollowUpRow(create: create, filter: filter),
          ],
        );
      },
    );
  }

  /// The list with filters or an order on: chips and count above, "Show more" below.
  Widget _filtered(BuildContext context, SuccessWatchPatientsState state) {
    final int total = state.total ?? state.patients.length;
    final Widget body = state.patients.isEmpty
        ? AppEmptyState(
            icon: AppIcons.filter,
            title: PatientsStrings.filterNoMatches.tr(),
            body: PatientsStrings.filterNoMatchesBody.tr(),
            action: state.filter.isEmpty
                ? null
                : AppButton(
                    label: PatientsStrings.filterClearAll.tr(),
                    variant: AppButtonVariant.soft,
                    onPressed: context.read<WatchPatientsCubit>().clearFilter,
                  ),
          )
        : _table(context, state);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (_views != null) ...<Widget>[
          ActiveFiltersBar(state: state),
          const SizedBox(height: AppSizes.s12),
        ],
        // Enter the people listed into a flow (specs/017 T035); nothing where automation is not offered.
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: EnterManyButton(
            people: <EditorOption>[
              for (final PatientSummaryEntity p in state.patients)
                EditorOption(id: p.id, nameEn: p.fullName, detail: p.code),
            ],
          ),
        ),
        Expanded(child: body),
        if (total > state.patients.length) ShowMoreRow(shown: state.patients.length, total: total),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppPageHeader(
          title: PatientsStrings.title.tr(),
          primaryAction: AppButton(
            key: const ValueKey<String>('new_patient'),
            label: PatientsStrings.newPatient.tr(),
            icon: AppIcons.add,
            shortcutHint: 'F2',
            onPressed: _openRegister,
          ),
        ),
        _toolbar(context),
        const SizedBox(height: AppSizes.s16),
        Expanded(
          child: Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s24),
            child: BlocBuilder<WatchPatientsCubit, WatchPatientsState>(
              builder: (BuildContext context, WatchPatientsState state) {
                if (state is FailureWatchPatientsState) {
                  return AppErrorState(
                    message: state.failure.messageKey.tr(),
                    retryLabel: ErrorStrings.tryAgain.tr(),
                    onRetry: () => context.read<WatchPatientsCubit>().watch(query: _search.text),
                  );
                }
                if (state is! SuccessWatchPatientsState) {
                  return const AppSkeleton();
                }
                if (state.isFiltered) {
                  return _filtered(context, state);
                }
                if (state.patients.isEmpty && state.query.isEmpty) {
                  return _WithUpdatingLine(
                    child: AppEmptyState(
                      icon: AppIcons.emptyPatients,
                      title: PatientsStrings.emptyTitle.tr(),
                      body: PatientsStrings.emptyBody.tr(),
                      action: AppButton(
                        label: PatientsStrings.newPatient.tr(),
                        icon: AppIcons.add,
                        shortcutHint: 'F2',
                        variant: AppButtonVariant.soft,
                        onPressed: _openRegister,
                      ),
                    ),
                  );
                }
                if (state.patients.isEmpty) {
                  return AppEmptyState(
                    icon: AppIcons.search,
                    title: PatientsStrings.searchNoResults.tr(),
                    body: PatientsStrings.searchNoResultsBody.tr(),
                    action: AppButton(
                      key: const ValueKey<String>('register_typed'),
                      label: PatientsStrings.searchRegisterTyped.tr(
                        namedArgs: <String, String>{'text': state.query},
                      ),
                      icon: AppIcons.add,
                      variant: AppButtonVariant.soft,
                      onPressed: () => _registerTyped(state.query),
                    ),
                  );
                }
                return _plainList(context, state);
              },
            ),
          ),
        ),
      ],
    );
  }

  /// The list with no filter and the default order: the table, then how many of how many ("Showing 50 of 803" with
  /// "Show more"), or just the count when everyone is shown (QA round D, F6).
  Widget _plainList(BuildContext context, SuccessWatchPatientsState state) {
    final int? total = state.total;
    if (total == null) {
      return _table(context, state);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Expanded(child: _table(context, state)),
        if (total > state.patients.length)
          ShowMoreRow(shown: state.patients.length, total: total)
        else
          Padding(
            key: const ValueKey<String>('patients_count'),
            padding: const EdgeInsetsDirectional.only(top: AppSizes.s12),
            child: Text(
              PatientsStrings.countAll.tr(args: <String>['$total']),
              style: context.type.caption.copyWith(color: context.colors.textMuted),
            ),
          ),
      ],
    );
  }
}

/// While a new PC is still receiving the clinic's data, an empty list is not the truth yet:
/// say so above it instead of inviting the person to register someone who may already exist.
class _WithUpdatingLine extends StatelessWidget {
  const _WithUpdatingLine({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final SyncStatusCubit? cubit = _maybeSync(context);
    if (cubit == null) {
      return child;
    }
    return BlocBuilder<SyncStatusCubit, StreamState<SyncStatusEntity>>(
      bloc: cubit,
      builder: (BuildContext context, StreamState<SyncStatusEntity> state) {
        final bool updating =
            state is SuccessStreamState<SyncStatusEntity> && state.data.firstDownload;
        if (!updating) {
          return child;
        }
        return Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s12),
              child: Row(
                key: const ValueKey<String>('patients_updating'),
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: AppSizes.s8),
                  Text(
                    SyncStrings.updating.tr(),
                    style: context.type.caption.copyWith(color: context.colors.textMuted),
                  ),
                ],
              ),
            ),
            Expanded(child: child),
          ],
        );
      },
    );
  }

  static SyncStatusCubit? _maybeSync(BuildContext context) {
    try {
      return context.read<SyncStatusCubit>();
    } on ProviderNotFoundException {
      return null;
    }
  }
}
