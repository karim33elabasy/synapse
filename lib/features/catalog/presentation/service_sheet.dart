import 'dart:async';

import 'package:dartz/dartz.dart' show Either, Unit;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/licence/presentation/widgets/licence_write_scope.dart';
import 'package:synapse/core/strings/catalog_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_money_field.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/booking/domain/rules/follow_up_policy.dart';
import 'package:synapse/features/catalog/domain/entities/department_entity.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/domain/params/manage_params.dart';
import 'package:synapse/features/catalog/domain/usecases/manage_usecases.dart';
import 'package:synapse/features/catalog/presentation/item_cost_field.dart';
import 'package:synapse/features/catalog/presentation/manager/manage_catalog_cubit.dart';
import 'package:synapse/features/catalog/presentation/specialty_form.dart';

/// Saves the clinic price of a just-saved service (null clears nothing: no price given).
typedef SaveServicePrice = Future<void> Function(String itemId, Money price);

/// New service or change of one (specs/003 T080, simplified in the services redesign): name,
/// specialty, length and price first; the other-language name, type and code under "More details".
/// A name already used in the specialty asks first.
Future<void> showServiceSheet(
  BuildContext context, {
  required List<DepartmentEntity> departments,
  required String languageCode,
  required CurrentMember? member,
  required ManageCatalogCubit Function() createCubit,
  ServiceEntity? existing,
  String? departmentId,
  CurrencyCode? currency,
  SaveServicePrice? savePrice,
  Stream<List<DepartmentEntity>>? departmentsLive,
}) {
  return showAppSideSheet<void>(
    context,
    builder: (BuildContext sheet) {
      return BlocProvider<ManageCatalogCubit>(
        create: (_) => createCubit(),
        child: _ServiceForm(
          departments: departments,
          departmentsLive: departmentsLive,
          languageCode: languageCode,
          member: member,
          existing: existing,
          departmentId: departmentId,
          currency: currency,
          savePrice: savePrice,
          createCubit: createCubit,
          onClose: () => Navigator.of(sheet).pop(),
        ),
      );
    },
  );
}

/// The specialty form (new, or rename) on its own: [showSpecialtyForm], saved through a fresh
/// [ManageCatalogCubit]'s use case, so saving it never closes the sheet that opened it. Returns the
/// saved specialty with its names.
Future<DepartmentEntity?> showSpecialtyDialog(
  BuildContext context, {
  required CurrentMember? member,
  required ManageCatalogCubit Function() createCubit,
  required String languageCode,
  DepartmentEntity? existing,
  CurrencyCode? currency,
  Money? consultPrice,
}) {
  final ManageCatalogCubit cubit = createCubit();
  final SetSpecialtyConsultPriceUsecase? price = cubit.setConsultPriceUsecase;
  final SetDepartmentFollowUpUsecase? followUp = cubit.setDepartmentFollowUpUsecase;
  return showSpecialtyForm(
    context,
    member: member,
    existing: existing,
    currency: currency,
    consultPrice: consultPrice,
    save: (SaveDepartmentParams p) => cubit.saveDepartmentUsecase(params: p),
    // The consultation price and the follow-up rule are saved with the specialty (review B item 2).
    saveExtras: price == null || followUp == null
        ? null
        : (
            String id,
            String name, {
            Money? consultPrice,
            required bool followUpChanged,
            FollowUpPolicy? followUp,
          }) async {
            if (consultPrice != null) {
              final Either<Failure, Unit> r = await price(
                params: (
                  departmentId: id,
                  serviceName: CatalogStrings.consultName.tr(args: <String>[name]),
                  price: consultPrice,
                  member: member,
                ),
              );
              final Failure? f = r.fold((Failure f) => f, (_) => null);
              if (f != null) {
                return f;
              }
            }
            if (followUpChanged) {
              final Either<Failure, Unit> r = await cubit.setDepartmentFollowUpUsecase!(
                params: (id: id, policy: followUp?.toMap(), member: member),
              );
              return r.fold((Failure f) => f, (_) => null);
            }
            return null;
          },
  ).whenComplete(cubit.close);
}

/// Keeps a picker's specialties live (review B item 2: no snapshot list): [live] replaces the list
/// as it changes; a specialty just added here stays until the live list has it.
List<DepartmentEntity> mergeDepartments(
  List<DepartmentEntity> live,
  List<DepartmentEntity> pending,
) => <DepartmentEntity>[
  ...live,
  for (final DepartmentEntity d in pending)
    if (!live.any((DepartmentEntity l) => l.id == d.id)) d,
];

const List<int> _lengths = <int>[15, 20, 30, 45, 60];

class _ServiceForm extends StatefulWidget {
  const _ServiceForm({
    required this.departments,
    required this.languageCode,
    required this.member,
    required this.onClose,
    required this.createCubit,
    this.existing,
    this.departmentId,
    this.currency,
    this.savePrice,
    this.departmentsLive,
  });

  final List<DepartmentEntity> departments;

  /// The specialties as they change (a new one, a rename): the picker follows them.
  final Stream<List<DepartmentEntity>>? departmentsLive;
  final String languageCode;
  final CurrentMember? member;
  final ServiceEntity? existing;
  final String? departmentId;
  final CurrencyCode? currency;
  final SaveServicePrice? savePrice;
  final ManageCatalogCubit Function() createCubit;
  final VoidCallback onClose;

  @override
  State<_ServiceForm> createState() => _ServiceFormState();
}

class _ServiceFormState extends State<_ServiceForm> {
  late final TextEditingController _name;
  late final TextEditingController _other;
  late final TextEditingController _minutes;
  late final TextEditingController _code;
  late List<DepartmentEntity> _departments;
  StreamSubscription<List<DepartmentEntity>>? _live;

  /// Specialties added from this form that the live list has not shown yet.
  final List<DepartmentEntity> _pending = <DepartmentEntity>[];
  late String? _departmentId;
  late ServiceType _type;
  late int _length;
  bool _customLength = false;

  /// Slots in a row one booking takes on the doctor's grid; null works it out from the length.
  late int? _slots = widget.existing?.slots;
  bool _more = false;
  Money? _price;
  late ItemCost _cost;
  late bool _shownOnline = widget.existing?.shownOnline ?? true;

  String get _otherCode => widget.languageCode == 'ar' ? 'en' : 'ar';

  @override
  void initState() {
    super.initState();
    final ServiceEntity? e = widget.existing;
    _departments = widget.departments;
    _live = widget.departmentsLive?.listen((List<DepartmentEntity> l) {
      if (mounted) {
        setState(() => _departments = mergeDepartments(l, _pending));
      }
    });
    _name = TextEditingController(text: e?.name ?? '');
    _other = TextEditingController(text: e?.nameI18n[_otherCode] ?? '');
    _length = e?.durationMin ?? 30;
    _customLength = !_lengths.contains(_length);
    _minutes = TextEditingController(text: '$_length');
    _code = TextEditingController(text: e?.code ?? '');
    _departmentId =
        e?.departmentId ??
        widget.departmentId ??
        (_departments.isEmpty ? null : _departments.first.id);
    _type = e?.serviceType ?? ServiceType.consultation;
    _cost = (kind: e?.costKind ?? 'none', value: e?.costValue ?? 0);
    _more =
        (e?.code ?? '').isNotEmpty ||
        (e?.nameI18n[_otherCode] ?? '').isNotEmpty ||
        _cost.kind != 'none';
  }

  DepartmentEntity? _selectedDepartment() {
    for (final DepartmentEntity d in _departments) {
      if (d.id == _departmentId) {
        return d;
      }
    }
    return null;
  }

  @override
  void dispose() {
    unawaited(_live?.cancel());
    _name.dispose();
    _other.dispose();
    _minutes.dispose();
    _code.dispose();
    super.dispose();
  }

  int get _durationMin => _customLength ? (int.tryParse(_minutes.text.trim()) ?? 0) : _length;

  SaveServiceParams _params({bool confirmed = false}) {
    final String name = _name.text.trim();
    final String other = _other.text.trim();
    return SaveServiceParams(
      id: widget.existing?.id,
      departmentId: _departmentId ?? '',
      serviceType: _type,
      name: name,
      nameI18n: <String, String>{
        widget.languageCode: name,
        if (other.isNotEmpty) _otherCode: other,
      },
      durationMin: _durationMin,
      slots: _slots,
      code: _code.text.trim().isEmpty ? null : _code.text.trim(),
      confirmedDuplicate: confirmed,
      member: widget.member,
      costKind: _cost.kind,
      costValue: _cost.value,
      shownOnline: _shownOnline,
    );
  }

  Future<void> _addSpecialty() async {
    final DepartmentEntity? added = await showSpecialtyDialog(
      context,
      member: widget.member,
      languageCode: widget.languageCode,
      createCubit: widget.createCubit,
    );
    if (added == null || !mounted) {
      return;
    }
    // Shown at once with the name just typed; the live list replaces it when it arrives.
    setState(() {
      _departmentId = added.id;
      _pending.add(added);
      _departments = mergeDepartments(_departments, _pending);
    });
  }

  Future<void> _onSaved(String id) async {
    final Money? price = _price;
    if (price != null && widget.savePrice != null) {
      await widget.savePrice!(id, price);
    }
    if (!mounted) {
      return;
    }
    widget.onClose();
    AppToast.show(
      context,
      message: CatalogStrings.serviceSaved.tr(args: <String>[_name.text.trim()]),
      tone: AppTone.success,
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ManageCatalogCubit, ManageCatalogState>(
      listenWhen: (ManageCatalogState a, ManageCatalogState b) =>
          a.savedId != b.savedId || a.duplicateAsked != b.duplicateAsked,
      listener: (BuildContext context, ManageCatalogState state) async {
        if (state.savedId != null) {
          await _onSaved(state.savedId!);
          return;
        }
        if (state.duplicateAsked) {
          final bool yes = await showAppConfirm(
            context,
            title: CatalogStrings.duplicateTitle.tr(),
            body: CatalogStrings.nameExists.tr(),
            confirmLabel: CatalogStrings.duplicateConfirm.tr(),
            cancelLabel: CommonStrings.back.tr(),
          );
          if (yes && context.mounted) {
            unawaited(context.read<ManageCatalogCubit>().saveService(_params(confirmed: true)));
          }
        }
      },
      builder: (BuildContext context, ManageCatalogState state) {
        final ManageCatalogCubit cubit = context.read<ManageCatalogCubit>();
        return AppSideSheet(
          title: (widget.existing == null ? CatalogStrings.newService : CatalogStrings.saveService)
              .tr(),
          closeTooltip: CommonStrings.back.tr(),
          onCloseRequested: widget.onClose,
          footer: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: AppButton(
              key: const ValueKey<String>('service_save'),
              label: CatalogStrings.saveService.tr(),
              isLoading: state.busy,
              onPressed: state.busy || !LicenceWriteScope.canWrite(context)
                  ? null
                  : () => unawaited(cubit.saveService(_params())),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.s16,
            children: <Widget>[
              if (state.failure != null)
                AppStatusChip(label: state.failure!.messageKey.tr(), tone: AppTone.danger),
              AppTextField(
                key: const ValueKey<String>('service_name'),
                controller: _name,
                label: CatalogStrings.fieldName.tr(),
                help: CatalogStrings.infoName.tr(),
                description: CatalogStrings.descName.tr(),
                autofocus: true,
                onSubmitted: (_) => unawaited(cubit.saveService(_params())),
              ),
              AppSelect<DepartmentEntity>(
                key: const ValueKey<String>('service_specialty'),
                label: CatalogStrings.fieldSpecialty.tr(),
                help: CatalogStrings.infoSpecialty.tr(),
                description: CatalogStrings.descSpecialty.tr(),
                items: _departments,
                labelOf: (DepartmentEntity d) => d.displayName(widget.languageCode),
                value: _selectedDepartment(),
                placeholder: CatalogStrings.fieldSpecialty.tr(),
                onChanged: (DepartmentEntity d) => setState(() => _departmentId = d.id),
                addNewLabel: CatalogStrings.addSpecialty.tr(),
                onAddNew: () => unawaited(_addSpecialty()),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSizes.s8,
                children: <Widget>[
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: AppInfoLabel(
                      label: CatalogStrings.fieldMinutes.tr(),
                      help: CatalogStrings.infoMinutes.tr(),
                      description: CatalogStrings.descMinutes.tr(),
                    ),
                  ),
                  Wrap(
                    spacing: AppSizes.s8,
                    runSpacing: AppSizes.s8,
                    children: <Widget>[
                      for (final int m in _lengths)
                        AppChip(
                          key: ValueKey<String>('service_length_$m'),
                          label: CatalogStrings.minutes.tr(args: <String>['$m']),
                          selected: !_customLength && _length == m,
                          onPressed: () => setState(() {
                            _customLength = false;
                            _length = m;
                          }),
                        ),
                      AppChip(
                        key: const ValueKey<String>('service_length_other'),
                        label: CatalogStrings.lengthOther.tr(),
                        selected: _customLength,
                        onPressed: () => setState(() => _customLength = true),
                      ),
                    ],
                  ),
                  if (_customLength)
                    AppTextField(
                      key: const ValueKey<String>('service_minutes'),
                      controller: _minutes,
                      label: CatalogStrings.fieldMinutes.tr(),
                      kind: AppTextFieldKind.number,
                      ltr: true,
                    ),
                ],
              ),
              // How many of the doctor's slots in a row one booking takes (scheduling model).
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSizes.s8,
                children: <Widget>[
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: AppInfoLabel(
                      label: CatalogStrings.fieldSlots.tr(),
                      help: CatalogStrings.infoSlots.tr(),
                      description: CatalogStrings.descSlots.tr(),
                    ),
                  ),
                  Wrap(
                    spacing: AppSizes.s8,
                    runSpacing: AppSizes.s8,
                    children: <Widget>[
                      for (final int? n in const <int?>[null, 1, 2, 3, 4])
                        AppChip(
                          key: ValueKey<String>('service_slots_${n ?? 'auto'}'),
                          label: n == null
                              ? CatalogStrings.slotsAuto.tr()
                              : CatalogStrings.slotsN.counted(n),
                          selected: _slots == n,
                          onPressed: () => setState(() => _slots = n),
                        ),
                    ],
                  ),
                ],
              ),
              AppCheckbox(
                key: const ValueKey<String>('service_shown_online'),
                value: _shownOnline,
                label: CatalogStrings.shownOnline.tr(),
                help: CatalogStrings.infoShownOnline.tr(),
                description: CatalogStrings.descShownOnline.tr(),
                onChanged: (bool v) => setState(() => _shownOnline = v),
              ),
              if (widget.existing == null && widget.currency != null && widget.savePrice != null)
                AppMoneyField(
                  key: const ValueKey<String>('service_price'),
                  currency: widget.currency!,
                  label: CatalogStrings.priceOptional.tr(),
                  help: CatalogStrings.infoPrice.tr(),
                  description: CatalogStrings.descPrice.tr(),
                  onChanged: (Money? m) => _price = m,
                ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: AppButton(
                  key: const ValueKey<String>('service_more'),
                  label: (_more ? CatalogStrings.lessDetails : CatalogStrings.moreDetails).tr(),
                  variant: AppButtonVariant.ghost,
                  onPressed: () => setState(() => _more = !_more),
                ),
              ),
              if (_more) ...<Widget>[
                AppTextField(
                  key: const ValueKey<String>('service_other_name'),
                  controller: _other,
                  label: CatalogStrings.otherLanguageName.tr(
                    args: <String>[_otherCode.toUpperCase()],
                  ),
                  help: CatalogStrings.infoOtherName.tr(),
                  description: CatalogStrings.descOtherName.tr(),
                  ltr: _otherCode == 'en',
                ),
                Column(
                  key: const ValueKey<String>('service_type'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: AppSizes.s8,
                  children: <Widget>[
                    AppInfoLabel(
                      label: CatalogStrings.fieldType.tr(),
                      help: CatalogStrings.infoType.tr(),
                      description: CatalogStrings.descType.tr(),
                      style: context.type.label,
                    ),
                    Wrap(
                      spacing: AppSizes.s8,
                      runSpacing: AppSizes.s8,
                      children: <Widget>[
                        for (final (ServiceType t, String label) in <(ServiceType, String)>[
                          (ServiceType.consultation, CatalogStrings.typeConsultation),
                          (ServiceType.followUp, CatalogStrings.typeFollowUp),
                          (ServiceType.procedure, CatalogStrings.typeProcedure),
                          (ServiceType.session, CatalogStrings.typeSession),
                          (ServiceType.other, CatalogStrings.typeOther),
                        ])
                          AppChip(
                            key: ValueKey<String>('service_type_${t.name}'),
                            label: label.tr(),
                            selected: _type == t,
                            onPressed: () => setState(() => _type = t),
                          ),
                      ],
                    ),
                  ],
                ),
                AppTextField(
                  key: const ValueKey<String>('service_code'),
                  controller: _code,
                  label: CatalogStrings.fieldCode.tr(),
                  help: CatalogStrings.infoCode.tr(),
                  description: CatalogStrings.descCode.tr(),
                  ltr: true,
                ),
                if (widget.currency != null)
                  ItemCostField(
                    initial: _cost,
                    currency: widget.currency!,
                    onChanged: (ItemCost c) => _cost = c,
                  ),
              ],
            ],
          ),
        );
      },
    );
  }
}
