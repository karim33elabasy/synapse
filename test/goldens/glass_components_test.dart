import 'dart:async';

import 'package:flutter/material.dart';
// ignore: depend_on_referenced_packages
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/settings/domain/effects_setting.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_theme.dart';
import 'package:synapse/core/theme/density.dart';
import 'package:synapse/core/theme/effects/app_effects.dart';
import 'package:synapse/core/widgets/app_ambient_canvas.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_glass.dart';
import 'package:synapse/core/widgets/app_gradient_badge.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_kpi_tile.dart';
import 'package:synapse/core/widgets/app_search_overlay.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_table.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';

import '../helpers/pump_app.dart';

String _t(Locale l, String en, String ar) => l.languageCode == 'ar' ? ar : en;

const List<(String, String, String, String)> _people = <(String, String, String, String)>[
  ('Amal Hassan', 'أمل حسن', 'LOC-A-000006', '+20 100 123 4567'),
  ('Omar Ali', 'عمر علي', 'LOC-A-000005', '+20 112 888 8888'),
  ('Mona Ali', 'منى علي', 'LOC-A-000004', '+20 115 555 5555'),
  ('Mohamed Ahmed', 'محمد أحمد', 'LOC-A-000003', '+20 120 345 6789'),
  ('Fatma Mahmoud', 'فاطمة محمود', 'LOC-A-000002', '+20 111 987 6543'),
  ('Ahmed Mostafa', 'أحمد مصطفى', 'LOC-A-000001', '+20 101 234 5678'),
];

/// The busy page every glass layer floats over: the ambient canvas, a chip row and a table.
Widget _page(Locale l) {
  return AppAmbientCanvas(
    child: Padding(
      padding: const EdgeInsets.all(AppSizes.s24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s12,
        children: <Widget>[
          Wrap(
            spacing: AppSizes.s8,
            children: <Widget>[
              AppChip(label: _t(l, 'All', 'الكل'), selected: true, onPressed: () {}),
              AppChip(label: _t(l, 'Today', 'النهارده'), onPressed: () {}),
              AppStatusChip(label: _t(l, 'Owes', 'عليه رصيد'), tone: AppTone.warning),
            ],
          ),
          SizedBox(
            height: 320,
            child: AppTable<(String, String, String, String)>(
              items: _people,
              idOf: ((String, String, String, String) p) => p.$3,
              onOpen: (_) {},
              columns: <AppTableColumn<(String, String, String, String)>>[
                AppTableColumn<(String, String, String, String)>(
                  label: _t(l, 'Name', 'الاسم'),
                  flex: 2,
                  cell: (BuildContext c, (String, String, String, String) p) =>
                      Text(_t(l, p.$1, p.$2)),
                ),
                AppTableColumn<(String, String, String, String)>(
                  label: _t(l, 'Code', 'الكود'),
                  cell: (BuildContext c, (String, String, String, String) p) => AppCodeLike(p.$3),
                ),
                AppTableColumn<(String, String, String, String)>(
                  label: _t(l, 'Phone', 'التليفون'),
                  flex: 2,
                  cell: (BuildContext c, (String, String, String, String) p) =>
                      Text(p.$4, textDirection: TextDirection.ltr),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// A code cell (kept local so the page needs nothing else from the app).
class AppCodeLike extends StatelessWidget {
  const AppCodeLike(this.code, {super.key});

  final String code;

  @override
  Widget build(BuildContext context) => Text(code, textDirection: TextDirection.ltr);
}

Future<void> _pumpScene(
  WidgetTester tester, {
  required Locale locale,
  required bool dark,
  required EffectsLevel level,
  required Widget home,
  Size size = const Size(820, 520),
}) async {
  await setSurface(tester, size);
  FocusManager.instance.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
  addTearDown(() => FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: dark ? AppTheme.dark(locale) : AppTheme.light(locale),
      locale: locale,
      supportedLocales: <Locale>[locale],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (BuildContext context, Widget? child) => BackdropGroup(
        child: AppEffects(
          level: level,
          reduceMotion: false,
          child: AppDensity(isTouch: false, child: child!),
        ),
      ),
      home: Scaffold(body: home),
    ),
  );
  await tester.pump();
}

/// Goldens for the glass components at Full, Light and Off (specs/020 T050): a card, a KPI tile,
/// a focused primary button, a dialog, a side sheet over a table, a toast and the search overlay.
void main() {
  tearDown(GlassGuard.debugReset);

  for (final EffectsLevel level in EffectsLevel.values) {
    for (final ({String name, Locale locale, bool dark}) combo in fourCombos) {
      final Locale l = combo.locale;
      final String tag = '${level.value}_${combo.name}';

      testWidgets('glass cards $tag', (WidgetTester tester) async {
        await _pumpScene(
          tester,
          locale: l,
          dark: combo.dark,
          level: level,
          home: AppAmbientCanvas(
            child: Padding(
              padding: const EdgeInsets.all(AppSizes.s24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSizes.s16,
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: AppSizes.s16,
                    children: <Widget>[
                      Expanded(
                        child: AppKpiTile(
                          label: _t(l, 'Collected today', 'المحصّل النهارده'),
                          value: '13,486',
                        ),
                      ),
                      Expanded(
                        child: AppKpiTile(
                          label: _t(l, 'New leads', 'عملاء جدد'),
                          value: '32',
                          help: _t(l, 'Leads since Sunday.', 'العملاء من الأحد.'),
                        ),
                      ),
                      const AppGradientBadge(text: 'A-27'),
                    ],
                  ),
                  AppCard(
                    hero: true,
                    child: Text(_t(l, 'Hero card with the thread', 'كارت رئيسي بالخيط')),
                  ),
                  AppCard(child: Text(_t(l, 'A glass card', 'كارت زجاجي'))),
                  Row(
                    spacing: AppSizes.s12,
                    children: <Widget>[
                      AppButton(
                        label: _t(l, 'New patient', 'مريض جديد'),
                        icon: AppIcons.add,
                        autofocus: true,
                        onPressed: () {},
                      ),
                      AppButton(
                        label: _t(l, 'Cancel', 'إلغاء'),
                        variant: AppButtonVariant.secondary,
                        onPressed: () {},
                      ),
                      SizedBox(
                        width: 220,
                        child: AppTextField(
                          autofocus: false,
                          placeholder: _t(l, 'Search', 'بحث'),
                          kind: AppTextFieldKind.search,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('images/glass_cards_$tag.png'),
        );
      });

      testWidgets('glass dialog $tag', (WidgetTester tester) async {
        await _pumpScene(tester, locale: l, dark: combo.dark, level: level, home: _page(l));
        unawaited(
          showAppDialog<void>(
            tester.element(find.byType(Scaffold)),
            builder: (BuildContext context) => AppDialog(
              title: _t(l, 'Cancel this booking?', 'تلغي الحجز ده؟'),
              body: Text(
                _t(
                  l,
                  'The slot at 10:30 opens up again for other patients.',
                  'الميعاد الساعة 10:30 هيفضى لمرضى تانيين.',
                ),
              ),
              actions: <Widget>[
                AppButton(
                  label: _t(l, 'Keep it', 'سيبه'),
                  variant: AppButtonVariant.ghost,
                  onPressed: () {},
                ),
                AppButton(
                  label: _t(l, 'Cancel booking', 'إلغاء الحجز'),
                  variant: AppButtonVariant.danger,
                  onPressed: () {},
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('images/glass_dialog_$tag.png'),
        );
      });

      testWidgets('glass side sheet $tag', (WidgetTester tester) async {
        await _pumpScene(tester, locale: l, dark: combo.dark, level: level, home: _page(l));
        unawaited(
          showAppSideSheet<void>(
            tester.element(find.byType(Scaffold)),
            width: 380,
            builder: (BuildContext context) => AppSideSheet(
              title: _t(l, 'New patient', 'مريض جديد'),
              closeTooltip: _t(l, 'Close', 'إغلاق'),
              onCloseRequested: () => Navigator.of(context).pop(),
              footer: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                spacing: AppSizes.s8,
                children: <Widget>[
                  AppButton(
                    label: _t(l, 'Cancel', 'إلغاء'),
                    variant: AppButtonVariant.ghost,
                    onPressed: () {},
                  ),
                  AppButton(label: _t(l, 'Save', 'حفظ'), onPressed: () {}),
                ],
              ),
              child: Column(
                spacing: AppSizes.s16,
                children: <Widget>[
                  AppTextField(label: _t(l, 'Full name', 'الاسم بالكامل')),
                  AppTextField(
                    label: _t(l, 'Phone', 'التليفون'),
                    kind: AppTextFieldKind.phone,
                    placeholder: '+20 100 000 0000',
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('images/glass_sheet_$tag.png'),
        );
      });

      testWidgets('glass toast and search $tag', (WidgetTester tester) async {
        await _pumpScene(
          tester,
          locale: l,
          dark: combo.dark,
          level: level,
          home: Stack(
            children: <Widget>[
              _page(l),
              Positioned.fill(
                child: ColoredBox(
                  color: AppTheme.light(l).colorScheme.scrim.withValues(alpha: 0.2),
                ),
              ),
              AppSearchOverlay(
                placeholder: _t(l, 'Search patients', 'ابحث عن مريض'),
                items: <SearchOverlayItem>[
                  SearchOverlayItem(
                    id: '1',
                    title: _t(l, 'Amal Hassan', 'أمل حسن'),
                    icon: AppIcons.user,
                  ),
                  SearchOverlayItem(
                    id: '2',
                    title: _t(l, 'Omar Ali', 'عمر علي'),
                    icon: AppIcons.user,
                  ),
                ],
                onQuery: (_) {},
                onSelect: (_) {},
                onClose: () {},
              ),
            ],
          ),
        );
        AppToast.show(
          tester.element(find.byType(Scaffold)),
          message: _t(l, 'Patient saved', 'اتحفظ المريض'),
          actionLabel: _t(l, 'Undo', 'تراجع'),
          onAction: () {},
          duration: const Duration(seconds: 4),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('images/glass_toast_search_$tag.png'),
        );
      });
    }
  }
}
