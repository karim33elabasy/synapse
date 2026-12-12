import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/utils/time_input.dart';

int _t(int h, [int m = 0]) => h * 60 + m;

void main() {
  const ({int start, int end}) evening = (start: 17 * 60, end: 23 * 60);
  const ({int start, int end}) morning = (start: 8 * 60, end: 14 * 60);

  test('reception\'s ways of typing a time', () {
    expect(TimeInput.parseSmart('7', window: evening), _t(19));
    expect(TimeInput.parseSmart('7م', window: morning), _t(19));
    expect(TimeInput.parseSmart('7 م', window: morning), _t(19));
    expect(TimeInput.parseSmart('7ص', window: evening), _t(7));
    expect(TimeInput.parseSmart('730', window: evening), _t(19, 30));
    expect(TimeInput.parseSmart('7:30', window: evening), _t(19, 30));
    expect(TimeInput.parseSmart('7.30', window: evening), _t(19, 30));
    expect(TimeInput.parseSmart('19'), _t(19));
    expect(TimeInput.parseSmart('1930'), _t(19, 30));
    expect(
      TimeInput.parseSmart('0730', window: evening),
      _t(7, 30),
      reason: 'a leading 0 means morning',
    );
    expect(TimeInput.parseSmart('٧:٣٠ م'), _t(19, 30));
    expect(TimeInput.parseSmart('٧ونص', window: evening), _t(19, 30));
    expect(TimeInput.parseSmart('7 pm'), _t(19));
    expect(TimeInput.parseSmart('7 مساءً', window: morning), _t(19));
  });

  test('a bare hour lands inside the doctor\'s hours', () {
    expect(TimeInput.parseSmart('9', window: morning), _t(9));
    expect(TimeInput.parseSmart('2', window: morning), _t(14));
    expect(TimeInput.parseSmart('10', window: evening), _t(22));
    // An overnight window (20:00–02:00): «1» is after midnight.
    expect(TimeInput.parseSmart('1', window: (start: 20 * 60, end: 26 * 60)), _t(1));
  });

  test('both halves fit: the one nearest the anchor, else the evening', () {
    const ({int start, int end}) day = (start: 9 * 60, end: 23 * 60);
    expect(TimeInput.parseSmart('10', window: day, anchor: _t(9)), _t(10));
    expect(TimeInput.parseSmart('10', window: day, anchor: _t(21)), _t(22));
    expect(TimeInput.parseSmart('10', window: day), _t(22));
  });

  test('the ways people type 9 in the morning or 9 at night never flip AM and PM', () {
    const ({int start, int end}) startWindow = (start: 7 * 60, end: 18 * 60 + 30);
    expect(TimeInput.parseSmart('9', window: startWindow), _t(9), reason: 'a bare start hour');
    expect(TimeInput.parseSmart('9am'), _t(9));
    expect(TimeInput.parseSmart('9 am'), _t(9));
    expect(TimeInput.parseSmart('9 AM'), _t(9));
    expect(TimeInput.parseSmart('9:00 AM', window: evening), _t(9), reason: 'a marker always wins');
    expect(TimeInput.parseSmart('9pm', window: morning), _t(21));
    expect(TimeInput.parseSmart('9:30 pm'), _t(21, 30));
    expect(TimeInput.parseSmart('21:00'), _t(21));
    expect(TimeInput.parseSmart('٩ص'), _t(9));
    expect(TimeInput.parseSmart('٩ ص', window: evening), _t(9));
    expect(TimeInput.parseSmart('٩م', window: morning), _t(21));
    expect(TimeInput.parseSmart('٩:٣٠ ص'), _t(9, 30));
    expect(TimeInput.parseSmart('12 am'), _t(0));
    expect(TimeInput.parseSmart('12 pm'), _t(12));
    expect(TimeInput.parseSmart('5', window: startWindow), _t(17), reason: 'an evening start');
  });

  test('not a time', () {
    expect(TimeInput.parseSmart(''), isNull);
    expect(TimeInput.parseSmart('7:75'), isNull);
    expect(TimeInput.parseSmart('25'), isNull);
    expect(TimeInput.parseSmart('abc'), isNull);
    expect(TimeInput.parseSmart('19 ص'), isNull);
  });
}
