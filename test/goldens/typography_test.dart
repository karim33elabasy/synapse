import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/theme/app_zoom.dart';
import 'package:synapse/core/widgets/app_kpi_tile.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_table.dart';
import 'package:synapse/core/widgets/app_text_field.dart';

import '../helpers/pump_app.dart';

String _t(Locale l, String en, String ar) => l.languageCode == 'ar' ? ar : en;

class _Row {
  const _Row(this.name, this.phone, this.balance);
  final String name;
  final String phone;
  final String balance;
}

/// Typography goldens (specs/020 T030, research R8): Desk-like rows, a field, a table and a
/// key-figure tile at display sizes 80%, 100% and 125%, in both themes and both scripts, to
/// catch clipped or wrongly spaced Kufi and Space Grotesk glyphs.
void main() {
  for (final int zoom in <int>[80, 100, 125]) {
    for (final ({String name, Locale locale, bool dark}) combo in fourCombos) {
      final Locale l = combo.locale;
      testWidgets('typography at $zoom% ${combo.name}', (WidgetTester tester) async {
        await pumpComponent(
          tester,
          AppZoomScope(
            chosen: zoom,
            onChanged: (_) {},
            child: Builder(
              builder: (BuildContext context) {
                final AppColors c = context.colors;
                final AppTypography t = context.type;
                final List<_Row> rows = <_Row>[
                  _Row(_t(l, 'Amal Hassan', 'أمل حسن'), '+20 100 123 4567', '1,111.11'),
                  _Row(_t(l, 'Omar Ali', 'عمر علي'), '+20 112 888 8888', '8,888.88'),
                ];
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: AppSizes.s12,
                  children: <Widget>[
                    Text(
                      _t(l, 'Today: 12 patients waiting', 'النهارده: ١٢ مريض مستني'),
                      style: t.title.copyWith(color: c.textPrimary),
                    ),
                    Text(
                      _t(
                        l,
                        'Reception, desk 2 · 3 appointments in the next hour',
                        'الاستقبال، مكتب ٢ · ٣ مواعيد في الساعة الجاية',
                      ),
                      style: t.body.copyWith(color: c.textSecondary),
                    ),
                    Row(
                      spacing: AppSizes.s12,
                      children: <Widget>[
                        AppAvatar(name: _t(l, 'Amal Hassan', 'عمر علي')),
                        AppAvatar(name: _t(l, 'Omar Ali', 'علي عمر'), size: AppSizes.s24),
                        Expanded(
                          child: AppListTile(
                            title: _t(l, 'Amal Hassan', 'أمل حسن'),
                            description: _t(l, 'Booked for 10:30', 'محجوزة الساعة ١٠:٣٠'),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(
                      width: 360,
                      child: AppTextField(
                        label: _t(l, 'Patient name', 'اسم المريض'),
                        hint: _t(l, 'As on the national ID', 'زي البطاقة'),
                        placeholder: _t(l, 'Full name', 'الاسم بالكامل'),
                      ),
                    ),
                    SizedBox(
                      height: 150,
                      child: AppTable<_Row>(
                        columns: <AppTableColumn<_Row>>[
                          AppTableColumn<_Row>(
                            label: _t(l, 'Name', 'الاسم'),
                            flex: 2,
                            cell: (BuildContext _, _Row r) => Text(r.name, style: t.body),
                          ),
                          AppTableColumn<_Row>(
                            label: _t(l, 'Phone', 'التليفون'),
                            flex: 2,
                            cell: (BuildContext _, _Row r) => Text(
                              r.phone,
                              textDirection: TextDirection.ltr,
                              style: t.numeric(t.body),
                            ),
                          ),
                          AppTableColumn<_Row>(
                            label: _t(l, 'Balance', 'الرصيد'),
                            endAligned: true,
                            cell: (BuildContext _, _Row r) =>
                                Text(r.balance, style: t.numeric(t.body)),
                          ),
                        ],
                        items: rows,
                        idOf: (_Row r) => r.phone,
                        onOpen: (_Row _) {},
                      ),
                    ),
                    SizedBox(
                      width: 220,
                      child: AppKpiTile(
                        label: _t(l, 'Collected today', 'المحصّل النهارده'),
                        value: _t(l, '13,486 EGP', '13,486 ج.م'),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          locale: l,
          dark: combo.dark,
          size: const Size(720, 800),
        );
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('images/typography_${zoom}_${combo.name}.png'),
        );
      });
    }
  }
}
