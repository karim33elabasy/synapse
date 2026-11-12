import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/error_strings.dart';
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
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_table.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/core/widgets/app_value_text.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/patients/presentation/manager/watch_patients_cubit.dart';
import 'package:synapse/features/patients/presentation/patients_factory.dart';
import 'package:synapse/features/patients/presentation/widgets/register_patient_sheet.dart';

/// A request to open the register sheet, optionally with text carried over from a search.
class RegisterRequest {
  const RegisterRequest({this.name, this.phone});

  final String? name;
  final String? phone;
}

/// The patient list: search, the recent or matching patients, and "New patient".
class PatientsScreen extends StatefulWidget {
  const PatientsScreen({this.registerRequest, super.key});

  /// Set when the screen was opened to register (F2, or "register what I typed").
  final RegisterRequest? registerRequest;

  @override
  State<PatientsScreen> createState() => _PatientsScreenState();
}

class _PatientsScreenState extends State<PatientsScreen> {
  final TextEditingController _search = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  final FocusNode _tableFocus = FocusNode();
  String? _highlightedId;
  bool _sheetOpen = false;

  @override
  void initState() {
    super.initState();
    context.read<WatchPatientsCubit>().watch();
    _handleRequest();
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
    final bool looksLikePhone = RegExp('^[0-9٠-٩+ ]+\$').hasMatch(text);
    _openRegister(name: looksLikePhone ? null : text, phone: looksLikePhone ? text : null);
  }

  List<AppTableColumn<PatientSummaryEntity>> _columns(BuildContext context) {
    final AppColors c = context.colors;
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
      AppTableColumn<PatientSummaryEntity>(
        label: PatientsStrings.colChanged.tr(),
        flex: 2,
        cell: (_, PatientSummaryEntity p) => AppDateText(p.updatedAt, withTime: true),
      ),
    ];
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
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: AppTextField(
                key: const ValueKey<String>('patients_search'),
                controller: _search,
                focusNode: _searchFocus,
                kind: AppTextFieldKind.search,
                placeholder: PatientsStrings.searchPlaceholder.tr(),
                textInputAction: TextInputAction.search,
                onChanged: context.read<WatchPatientsCubit>().search,
                onSubmitted: (_) => _tableFocus.requestFocus(),
              ),
            ),
          ),
        ),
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
                return AppTable<PatientSummaryEntity>(
                  columns: _columns(context),
                  items: state.patients,
                  idOf: (PatientSummaryEntity p) => p.id,
                  highlightedId: _highlightedId,
                  focusNode: _tableFocus,
                  onOpen: (PatientSummaryEntity p) => context.go(AppRoutes.patient(p.id)),
                );
              },
            ),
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
