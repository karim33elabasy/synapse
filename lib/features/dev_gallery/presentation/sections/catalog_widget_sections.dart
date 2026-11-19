import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/gallery_strings.dart';
import 'package:synapse/core/strings/time_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/time_input.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_money.dart';
import 'package:synapse/core/widgets/app_money_field.dart';
import 'package:synapse/core/widgets/app_reason_dialog.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_tabs.dart';
import 'package:synapse/core/widgets/app_time_field.dart';
import 'package:synapse/core/widgets/app_week_grid.dart';
import 'package:synapse/features/dev_gallery/presentation/sections/gallery_section.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/covered_for_label.dart';

/// The slice 003 components: money, checkboxes, tabs, searchable choice, reason, time and week grid.
class CatalogWidgetSections extends StatefulWidget {
  const CatalogWidgetSections({super.key});

  @override
  State<CatalogWidgetSections> createState() => _CatalogWidgetSectionsState();
}

class _CatalogWidgetSectionsState extends State<CatalogWidgetSections> {
  static final CurrencyCode _egp = CurrencyCode.of('EGP');
  static final CurrencyCode _kwd = CurrencyCode.of('KWD');
  static const List<String> _specialties = <String>[
    'Dentistry',
    'Dermatology',
    'Physiotherapy',
    'Paediatrics',
  ];
  String _tab = 'a';
  bool _checked = true;
  String? _specialty = 'Dentistry';
  int? _time = 17 * 60;
  Money? _price = Money(25000, CurrencyCode.of('EGP'));
  String? _reason;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    void noop() {}
    return Column(
      children: <Widget>[
        GallerySection(
          title: GalleryStrings.money.tr(),
          child: Wrap(
            spacing: AppSizes.s24,
            runSpacing: AppSizes.s16,
            children: <Widget>[
              GalleryExample(label: _egp.code, child: AppMoney(Money(25000, _egp))),
              GalleryExample(label: _kwd.code, child: AppMoney(Money(12250, _kwd))),
              SizedBox(
                width: 240,
                child: AppMoneyField(
                  currency: _egp,
                  initial: _price,
                  label: GalleryStrings.price.tr(),
                  onSubmitted: (Money? m) => setState(() => _price = m),
                ),
              ),
            ],
          ),
        ),
        GallerySection(
          title: GalleryStrings.coveredFor.tr(),
          child: Wrap(
            spacing: AppSizes.s24,
            runSpacing: AppSizes.s16,
            children: <Widget>[
              GalleryExample(
                label: GalleryStrings.ownDoctor.tr(),
                child: const CoveredForLabel(doctorName: 'Dr Hany Adel'),
              ),
              GalleryExample(
                label: GalleryStrings.substitute.tr(),
                child: const CoveredForLabel(
                  doctorName: 'Dr Mona Samir',
                  coveredForName: 'Dr Hany Adel',
                ),
              ),
            ],
          ),
        ),
        GallerySection(
          title: GalleryStrings.checkboxes.tr(),
          child: Wrap(
            spacing: AppSizes.s24,
            children: <Widget>[
              AppCheckbox(
                value: _checked,
                label: GalleryStrings.normal.tr(),
                onChanged: (bool v) => setState(() => _checked = v),
              ),
              AppCheckbox(value: false, label: GalleryStrings.disabled.tr()),
            ],
          ),
        ),
        GallerySection(
          title: GalleryStrings.tabs.tr(),
          child: AppTabs<String>(
            tabs: <AppTab<String>>[
              AppTab<String>(value: 'a', label: GalleryStrings.normal.tr()),
              AppTab<String>(value: 'b', label: GalleryStrings.loading.tr()),
              AppTab<String>(value: 'c', label: GalleryStrings.disabled.tr()),
            ],
            value: _tab,
            onChanged: (String v) => setState(() => _tab = v),
          ),
        ),
        GallerySection(
          title: GalleryStrings.select.tr(),
          child: SizedBox(
            width: 280,
            child: AppSelect<String>(
              items: _specialties,
              labelOf: (String s) => s,
              value: _specialty,
              placeholder: GalleryStrings.choose.tr(),
              onChanged: (String v) => setState(() => _specialty = v),
              onAddNew: noop,
              addNewLabel: GalleryStrings.addNew.tr(),
            ),
          ),
        ),
        GallerySection(
          title: GalleryStrings.reason.tr(),
          child: Row(
            children: <Widget>[
              AppButton(
                label: GalleryStrings.reason.tr(),
                variant: AppButtonVariant.secondary,
                onPressed: () async {
                  final String? picked = await showAppReasonDialog(
                    context,
                    title: GalleryStrings.reason.tr(),
                    presets: <String>[GalleryStrings.normal.tr(), GalleryStrings.loading.tr()],
                    confirmLabel: GalleryStrings.choose.tr(),
                    cancelLabel: CommonStrings.back.tr(),
                    typedLabel: GalleryStrings.reason.tr(),
                  );
                  if (picked != null) {
                    setState(() => _reason = picked);
                  }
                },
              ),
              const SizedBox(width: AppSizes.s12),
              if (_reason != null)
                Text(_reason!, style: context.type.body.copyWith(color: c.textSecondary)),
            ],
          ),
        ),
        GallerySection(
          title: GalleryStrings.time.tr(),
          child: SizedBox(
            width: 240,
            child: AppTimeField(
              value: _time,
              label: GalleryStrings.time.tr(),
              onChanged: (int? m) => setState(() => _time = m),
            ),
          ),
        ),
        GallerySection(
          title: GalleryStrings.week.tr(),
          child: AppWeekGrid<String>(
            rows: const <String>['Dr. Hala', 'Dr. Omar'],
            rowLabel: (String r) => r,
            weekStart: 6,
            today: DateTime(2026, 11, 12),
            blocksFor: (String row, int day) => day == 4 && row == 'Dr. Hala'
                ? <Widget>[
                    Text(
                      TimeInput.clock(
                        17 * 60,
                        amLabel: TimeStrings.am.tr(),
                        pmLabel: TimeStrings.pm.tr(),
                      ),
                      style: context.type.caption,
                    ),
                  ]
                : const <Widget>[],
          ),
        ),
      ],
    );
  }
}
