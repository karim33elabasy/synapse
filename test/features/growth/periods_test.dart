import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/growth/domain/entities/growth_period.dart';
import 'package:synapse/features/growth/domain/rules/horizons.dart';
import 'package:synapse/features/growth/domain/rules/periods.dart';

/// specs/019 T012: periods, weeks and horizons (research R6, R7).
void main() {
  final DateTime today = DateTime(2026, 11, 25); // a Wednesday

  test('month ends of 31-day, 30-day and February months', () {
    expect(GrowthPeriods.monthEnd(DateTime(2026, 10, 9)), DateTime(2026, 10, 31));
    expect(GrowthPeriods.monthEnd(DateTime(2026, 11, 9)), DateTime(2026, 11, 30));
    expect(GrowthPeriods.monthEnd(DateTime(2026, 2, 1)), DateTime(2026, 2, 28));
    expect(GrowthPeriods.monthEnd(DateTime(2028, 2, 1)), DateTime(2028, 2, 29));
  });

  test('weeks start on Saturday by default, and on the clinic\'s weekday when set', () {
    expect(GrowthPeriods.weekStartOf(today), DateTime(2026, 11, 21));
    expect(GrowthPeriods.weekStartOf(DateTime(2026, 11, 7)), DateTime(2026, 11, 7));
    expect(GrowthPeriods.weekStartOf(DateTime(2026, 11, 13)), DateTime(2026, 11, 7));
    expect(GrowthPeriods.weekStartOf(today, weekStart: DateTime.monday), DateTime(2026, 11, 23));
    expect(GrowthPeriods.weekStartOf(today, weekStart: DateTime.sunday), DateTime(2026, 11, 22));
  });

  test('a clinic day starts at the day-change hour', () {
    expect(
      GrowthPeriods.clinicDay(DateTime(2026, 11, 25, 2, 30), dayChangeHour: 4),
      DateTime(2026, 11, 24),
    );
    expect(
      GrowthPeriods.clinicDay(DateTime(2026, 11, 25, 4), dayChangeHour: 4),
      DateTime(2026, 11, 25),
    );
    expect(
      GrowthPeriods.clinicDay(DateTime(2026, 11, 1, 1), dayChangeHour: 4),
      DateTime(2026, 10, 31),
    );
    expect(GrowthPeriods.clinicDay(DateTime(2026, 11, 25, 0, 5)), DateTime(2026, 11, 25));
  });

  test('presets seen from 25 Nov 2026', () {
    final GrowthPeriod last = GrowthPeriods.preset(GrowthPreset.lastMonth, today);
    expect(
      <DateTime>[last.from, last.to],
      <DateTime>[DateTime(2026, 10, 1), DateTime(2026, 10, 31)],
    );
    final GrowthPeriod month = GrowthPeriods.preset(GrowthPreset.thisMonth, today);
    expect(<DateTime>[month.from, month.to], <DateTime>[DateTime(2026, 11, 1), today]);
    final GrowthPeriod lastWeek = GrowthPeriods.preset(GrowthPreset.lastWeek, today);
    expect(
      <DateTime>[lastWeek.from, lastWeek.to],
      <DateTime>[DateTime(2026, 11, 14), DateTime(2026, 11, 20)],
    );
    final GrowthPeriod week = GrowthPeriods.preset(GrowthPreset.thisWeek, today);
    expect(<DateTime>[week.from, week.to], <DateTime>[DateTime(2026, 11, 21), today]);
    expect(GrowthPeriods.preset(GrowthPreset.today, today).days, 1);
  });

  test('the previous period has the same length and ends the day before', () {
    final GrowthPeriod oct = GrowthPeriod(from: DateTime(2026, 10, 1), to: DateTime(2026, 10, 31));
    final GrowthPeriod before = oct.previous();
    expect(before.days, 31);
    expect(
      <DateTime>[before.from, before.to],
      <DateTime>[DateTime(2026, 8, 31), DateTime(2026, 9, 30)],
    );
    final GrowthPeriod week = GrowthPeriod(from: DateTime(2026, 11, 7), to: DateTime(2026, 11, 13));
    expect(
      <DateTime>[week.previous().from, week.previous().to],
      <DateTime>[DateTime(2026, 10, 31), DateTime(2026, 11, 6)],
    );
    // Across Egypt's clock change (29 Oct 2026) a period keeps its calendar length.
    final GrowthPeriod span = GrowthPeriod(from: DateTime(2026, 10, 25), to: DateTime(2026, 11, 3));
    expect(span.days, 10);
    expect(span.previous().to, DateTime(2026, 10, 24));
  });

  test('a custom range is valid up to 400 days', () {
    expect(GrowthPeriod(from: DateTime(2026, 1, 1), to: DateTime(2027, 2, 4)).isValid, isTrue);
    expect(GrowthPeriod(from: DateTime(2026, 1, 1), to: DateTime(2027, 2, 5)).isValid, isFalse);
    expect(GrowthPeriod(from: DateTime(2026, 2, 1), to: DateTime(2026, 1, 31)).isValid, isFalse);
  });

  test(
    'horizons: the PC for recent periods, the months for closed months, else online or a dash',
    () {
      final GrowthPeriod oct = GrowthPeriod(
        from: DateTime(2026, 10, 1),
        to: DateTime(2026, 10, 31),
      );
      expect(
        GrowthHorizons.sourceFor(GrowthFigure.earned, oct, today, online: false),
        FigureSource.pc,
      );
      final GrowthPeriod may = GrowthPeriod(from: DateTime(2026, 5, 1), to: DateTime(2026, 6, 30));
      expect(
        GrowthHorizons.sourceFor(GrowthFigure.earned, may, today, online: false),
        FigureSource.months,
      );
      final GrowthPeriod mid = GrowthPeriod(from: DateTime(2026, 5, 10), to: DateTime(2026, 6, 20));
      expect(
        GrowthHorizons.sourceFor(GrowthFigure.earned, mid, today, online: false),
        FigureSource.needsInternet,
      );
      expect(
        GrowthHorizons.sourceFor(GrowthFigure.earned, mid, today, online: true),
        FigureSource.online,
      );
      expect(
        GrowthHorizons.sourceFor(GrowthFigure.other, mid, today, online: false),
        FigureSource.pc,
      );
      expect(
        GrowthHorizons.sourceFor(
          GrowthFigure.messages,
          oct,
          today,
          online: false,
          hasMonths: false,
        ),
        FigureSource.needsInternet,
      );
    },
  );
}
