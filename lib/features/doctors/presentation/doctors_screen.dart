import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/doctor_pay_strings.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_table.dart';
import 'package:synapse/core/widgets/app_tabs.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/catalog/domain/entities/department_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/presentation/doctor_actions.dart';
import 'package:synapse/features/doctors/presentation/doctor_sheet.dart';
import 'package:synapse/features/doctors/presentation/manager/doctor_cubits.dart';
import 'package:synapse/features/doctors/presentation/widgets/today_tab.dart';
import 'package:synapse/features/doctors/presentation/widgets/week_tab.dart';

enum _DoctorsTab { today, thisWeek, all }

/// Doctors (specs/003 T091). "All doctors" is live now; Today and This week wait for the working hours.
class DoctorsScreen extends StatefulWidget {
  const DoctorsScreen({required this.actions, super.key});

  final DoctorActions actions;

  @override
  State<DoctorsScreen> createState() => _DoctorsScreenState();
}

class _DoctorsScreenState extends State<DoctorsScreen> {
  _DoctorsTab _tab = _DoctorsTab.today;
  final TextEditingController _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<DepartmentEntity> _departments(BuildContext context) {
    final StreamState<List<DepartmentEntity>> state = context.watch<DepartmentsCubit>().state;
    return state is SuccessStreamState<List<DepartmentEntity>>
        ? state.data
        : const <DepartmentEntity>[];
  }

  @override
  Widget build(BuildContext context) {
    final List<DepartmentEntity> departments = _departments(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        AppPageHeader(
          title: DoctorsStrings.title.tr(),
          primaryAction: widget.actions.canManageDoctors
              ? AppButton(
                  label: DoctorsStrings.newDoctor.tr(),
                  icon: AppIcons.add,
                  onPressed: () => _create(context, departments),
                )
              : null,
        ),
        AppTabs<_DoctorsTab>(
          tabs: <AppTab<_DoctorsTab>>[
            AppTab<_DoctorsTab>(value: _DoctorsTab.today, label: DoctorsStrings.tabToday.tr()),
            AppTab<_DoctorsTab>(
              value: _DoctorsTab.thisWeek,
              label: DoctorsStrings.tabThisWeek.tr(),
            ),
            AppTab<_DoctorsTab>(value: _DoctorsTab.all, label: DoctorsStrings.tabAll.tr()),
          ],
          value: _tab,
          onChanged: (_DoctorsTab v) => setState(() => _tab = v),
        ),
        const SizedBox(height: AppSizes.s16),
        Expanded(
          child: switch (_tab) {
            _DoctorsTab.today => TodayTab(
              actions: widget.actions,
              onSeeWeek: () => setState(() => _tab = _DoctorsTab.thisWeek),
            ),
            _DoctorsTab.thisWeek => WeekTab(actions: widget.actions),
            _DoctorsTab.all => _allDoctors(context, departments),
          },
        ),
      ],
    );
  }

  Widget _allDoctors(BuildContext context, List<DepartmentEntity> departments) {
    final DoctorsListCubit cubit = context.read<DoctorsListCubit>();
    return BlocBuilder<DoctorsListCubit, StreamState<List<DoctorEntity>>>(
      builder: (BuildContext context, StreamState<List<DoctorEntity>> state) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: AppTextField(
                    controller: _search,
                    kind: AppTextFieldKind.search,
                    hint: DoctorsStrings.searchHint.tr(),
                    prefixIcon: AppIcons.search,
                    onChanged: (String q) => cubit.watch(query: q),
                  ),
                ),
                const SizedBox(width: AppSizes.s16),
                AppCheckbox(
                  value: cubit.includeInactive,
                  label: DoctorsStrings.showInactive.tr(),
                  onChanged: (bool v) => cubit.watch(includeInactive: v),
                ),
              ],
            ),
            const SizedBox(height: AppSizes.s16),
            Expanded(child: _list(context, state)),
          ],
        );
      },
    );
  }

  Widget _list(BuildContext context, StreamState<List<DoctorEntity>> state) {
    if (state is FailureStreamState<List<DoctorEntity>>) {
      return AppEmptyState(icon: AppIcons.doctors, title: state.failure.messageKey.tr());
    }
    if (state is! SuccessStreamState<List<DoctorEntity>>) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.data.isEmpty) {
      return AppEmptyState(
        icon: AppIcons.doctors,
        title: DoctorsStrings.emptyTitle.tr(),
        body: DoctorsStrings.emptyBody.tr(),
      );
    }
    return AppTable<DoctorEntity>(
      columns: _columns(context),
      items: state.data,
      idOf: (DoctorEntity d) => d.id,
      onOpen: (DoctorEntity d) => context.go(AppRoutes.doctorOf(d.id)),
    );
  }

  List<AppTableColumn<DoctorEntity>> _columns(BuildContext context) {
    final AppTypography t = context.type;
    return <AppTableColumn<DoctorEntity>>[
      AppTableColumn<DoctorEntity>(
        label: DoctorsStrings.columnName.tr(),
        flex: 3,
        cell: (BuildContext _, DoctorEntity d) => Text(d.displayName, style: t.bodyStrong),
      ),
      AppTableColumn<DoctorEntity>(
        label: DoctorsStrings.columnSpecialty.tr(),
        flex: 2,
        cell: (BuildContext _, DoctorEntity d) => Text(d.departmentName ?? AppFormat.emptyValue),
      ),
      AppTableColumn<DoctorEntity>(
        label: DoctorsStrings.columnPhone.tr(),
        flex: 2,
        cell: (BuildContext _, DoctorEntity d) => Text(d.phone ?? AppFormat.emptyValue),
      ),
      AppTableColumn<DoctorEntity>(
        label: DoctorsStrings.columnState.tr(),
        flex: 2,
        cell: (BuildContext _, DoctorEntity d) => AppStatusChip(
          label: (d.isActive ? DoctorsStrings.stateActive : DoctorsStrings.stateInactive).tr(),
          tone: d.isActive ? AppTone.success : AppTone.neutral,
        ),
      ),
      // How each doctor is paid (specs/015 T023).
      if (widget.actions.canManageDoctors)
        AppTableColumn<DoctorEntity>(
          label: DoctorPayStrings.setPayShort.tr(),
          cell: (BuildContext _, DoctorEntity d) => Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton(
              key: ValueKey<String>('doctor_pay_${d.id}'),
              label: DoctorPayStrings.setPayShort.tr(),
              icon: AppIcons.wallet,
              variant: AppButtonVariant.ghost,
              onPressed: () => context.go(AppRoutes.doctorPayOf(d.id)),
            ),
          ),
        ),
    ];
  }

  Future<void> _create(BuildContext context, List<DepartmentEntity> departments) async {
    final String? id = await showDoctorSheet(
      context,
      departments: departments,
      actions: widget.actions,
      departmentsLive: context
          .read<DepartmentsCubit>()
          .stream
          .map(
            (StreamState<List<DepartmentEntity>> s) =>
                s is SuccessStreamState<List<DepartmentEntity>> ? s.data : null,
          )
          .where((List<DepartmentEntity>? l) => l != null)
          .cast<List<DepartmentEntity>>(),
    );
    if (id != null && context.mounted) {
      AppToast.show(context, message: DoctorsStrings.saved.tr(), tone: AppTone.success);
      context.go(AppRoutes.doctorOf(id));
    }
  }
}
