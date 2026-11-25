import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/theme/app_theme.dart';
import 'package:synapse/core/theme/app_typography.dart';

const Locale _en = Locale('en');
const Locale _ar = Locale('ar', 'EG');

/// Name, getter, size, line height (English), Arabic extra, Latin family.
typedef _Row = (String, TextStyle Function(AppTypography), double, double, double, String);

final List<_Row> _rows = <_Row>[
  ('display', (AppTypography t) => t.display, 40, 46, 2, 'SpaceGrotesk'),
  ('headline', (AppTypography t) => t.headline, 26, 34, 2, 'SpaceGrotesk'),
  ('title', (AppTypography t) => t.title, 18, 26, 2, 'Inter'),
  ('subtitle', (AppTypography t) => t.subtitle, 16, 24, 4, 'Inter'),
  ('body', (AppTypography t) => t.body, 14, 24, 4, 'Inter'),
  ('bodyStrong', (AppTypography t) => t.bodyStrong, 14, 24, 4, 'Inter'),
  ('label', (AppTypography t) => t.label, 13, 18, 2, 'Inter'),
  ('caption', (AppTypography t) => t.caption, 12, 16, 2, 'Inter'),
];

double _width(String text, TextStyle style) {
  final TextPainter p = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
  )..layout();
  return p.width;
}

void main() {
  final AppTypography en = AppTypography.forLocale(_en);
  final AppTypography ar = AppTypography.forLocale(_ar);

  group('families', () {
    for (final _Row r in _rows) {
      test('${r.$1}: Latin family, Arabic family and fallback chains', () {
        final TextStyle l = r.$2(en);
        final TextStyle a = r.$2(ar);
        expect(l.fontFamily, r.$6);
        expect(l.fontFamilyFallback, <String>['NotoKufiArabic', 'IBMPlexSans']);
        expect(a.fontFamily, 'NotoKufiArabic');
        expect(a.fontFamilyFallback, <String>['Inter', 'IBMPlexSansArabic']);
      });
    }

    test('figure is Space Grotesk in both scripts, mono is JetBrains Mono', () {
      for (final AppTypography t in <AppTypography>[en, ar]) {
        expect(t.figure.fontFamily, 'SpaceGrotesk');
        expect(t.mono.fontFamily, 'JetBrainsMono');
      }
      expect(ar.mono.fontFamilyFallback, contains('NotoKufiArabic'));
    });
  });

  group('metrics', () {
    for (final _Row r in _rows) {
      test('${r.$1}: size, line height, Arabic extra, even leading', () {
        final TextStyle l = r.$2(en);
        final TextStyle a = r.$2(ar);
        expect(l.fontSize, r.$3);
        expect(l.height! * l.fontSize!, closeTo(r.$4, 1e-9));
        expect(a.fontSize, r.$3);
        expect(a.height! * a.fontSize!, closeTo(r.$4 + r.$5, 1e-9));
        expect(l.leadingDistribution, TextLeadingDistribution.even);
        expect(a.leadingDistribution, TextLeadingDistribution.even);
      });
    }

    test('figure 44/48 w500, mono 13/18 (+2 in Arabic), both with even leading', () {
      expect(en.figure.fontSize, 44);
      expect(en.figure.height! * 44, closeTo(48, 1e-9));
      expect(en.figure.fontWeight, FontWeight.w500);
      expect(ar.figure.height, en.figure.height);
      expect(en.mono.fontSize, 13);
      expect(en.mono.height! * 13, closeTo(18, 1e-9));
      expect(ar.mono.height! * 13, closeTo(20, 1e-9));
      expect(en.figure.leadingDistribution, TextLeadingDistribution.even);
      expect(en.mono.leadingDistribution, TextLeadingDistribution.even);
    });

    test('weights: 600 display/headline/title/bodyStrong, 500 subtitle/label', () {
      expect(en.display.fontWeight, FontWeight.w600);
      expect(en.title.fontWeight, FontWeight.w600);
      expect(en.bodyStrong.fontWeight, FontWeight.w600);
      expect(en.subtitle.fontWeight, FontWeight.w500);
      expect(en.label.fontWeight, FontWeight.w500);
      expect(en.body.fontWeight, FontWeight.w400);
    });
  });

  group('numbers', () {
    test('figure carries tabular figures', () {
      expect(en.figure.fontFeatures, contains(const FontFeature.tabularFigures()));
    });

    test('numeric() keeps the size and switches to Space Grotesk with tnum', () {
      for (final AppTypography t in <AppTypography>[en, ar]) {
        final TextStyle n = t.numeric(t.body);
        expect(n.fontFamily, 'SpaceGrotesk');
        expect(n.fontSize, t.body.fontSize);
        expect(n.height, t.body.height);
        expect(n.fontFeatures, contains(const FontFeature.tabularFigures()));
      }
    });

    test('numeric(body) lays out 1,111.11 and 8,888.88 at the same width', () {
      for (final AppTypography t in <AppTypography>[en, ar]) {
        final TextStyle n = t.numeric(t.body);
        expect(_width('1,111.11', n), closeTo(_width('8,888.88', n), 0.01));
      }
    });

    test('without tnum the digits differ in width (the feature is doing the work)', () {
      final TextStyle plain = en.body.copyWith(fontFamily: 'SpaceGrotesk');
      expect(_width('1,111.11', plain), isNot(closeTo(_width('8,888.88', plain), 0.01)));
    });
  });

  group('theme', () {
    test('textTheme maps figure to displayLarge and the theme uses the body family', () {
      final ThemeData d = AppTheme.dark(_ar);
      expect(d.textTheme.displayLarge!.fontFamily, 'SpaceGrotesk');
      expect(d.textTheme.bodyMedium!.fontFamily, 'NotoKufiArabic');
      final ThemeData l = AppTheme.light(_en);
      expect(l.textTheme.bodyMedium!.fontFamily, 'Inter');
      expect(l.textTheme.displayMedium!.fontFamily, 'SpaceGrotesk');
    });
  });

  group('fit', () {
    for (final Locale locale in <Locale>[_ar, _en]) {
      testWidgets('a 40-px control holds label (${locale.languageCode}) without overflow', (
        WidgetTester tester,
      ) async {
        final AppTypography t = AppTypography.forLocale(locale);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  height: 40,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        locale.languageCode == 'ar' ? 'حفظ وإغلاق اليوم ثُمَّ' : 'Save and close',
                        style: t.label,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        expect(tester.getSize(find.byType(Text)).height, lessThanOrEqualTo(40));
      });
    }
  });
}
