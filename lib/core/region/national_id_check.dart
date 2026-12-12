import 'package:synapse/core/region/country_profile.dart';

/// How a form treats the national ID. [off]: no check. [loose]: a wrong number only warns. [strict]: optional, but a
/// wrong number cannot be saved ("Optional, checked when entered"). [required]: registration needs a valid number.
enum NationalIdMode { strict, loose, off, required }

/// What an Egyptian national ID tells us.
class EgyptianIdInfo {
  const EgyptianIdInfo({required this.birthDate, required this.isMale, required this.governorate});

  final DateTime birthDate;
  final bool isMale;
  final String governorate;

  String get gender => isMale ? 'male' : 'female';
}

sealed class NationalIdResult {
  const NationalIdResult();

  /// Variant name as used in the shared case file.
  String get name;
  bool get isOk => this is NationalIdOk;
}

class NationalIdEmpty extends NationalIdResult {
  const NationalIdEmpty();
  @override
  String get name => 'empty';
}

class NationalIdOk extends NationalIdResult {
  const NationalIdOk(this.normalised, [this.info]);

  final String normalised;
  final EgyptianIdInfo? info;
  @override
  String get name => 'ok';
}

class NationalIdBadShape extends NationalIdResult {
  const NationalIdBadShape();
  @override
  String get name => 'badShape';
}

class NationalIdBadChecksum extends NationalIdResult {
  const NationalIdBadChecksum();
  @override
  String get name => 'badChecksum';
}

class NationalIdBadDate extends NationalIdResult {
  const NationalIdBadDate();
  @override
  String get name => 'badDate';
}

class NationalIdBadPlace extends NationalIdResult {
  const NationalIdBadPlace();
  @override
  String get name => 'badPlace';
}

abstract class EgyptianId {
  static const Set<int> _places = <int>{
    1, 2, 3, 4, //
    11, 12, 13, 14, 15, 16, 17, 18, 19,
    21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35,
    88,
  };

  /// Reads birth date, gender and governorate. Returns null when the shape,
  /// date or place is wrong. [id] must already be normalised.
  static EgyptianIdInfo? decode(String id) => _decode(id).$1;

  /// (info, failure). Failure is one of badShape, badDate, badPlace.
  static (EgyptianIdInfo?, NationalIdResult?) _decode(String id) {
    if (id.length != 14 || !RegExp(r'^[23][0-9]{13}$').hasMatch(id)) {
      return (null, const NationalIdBadShape());
    }
    final int year = (id[0] == '2' ? 1900 : 2000) + int.parse(id.substring(1, 3));
    final int month = int.parse(id.substring(3, 5));
    final int day = int.parse(id.substring(5, 7));
    final DateTime date = DateTime.utc(year, month, day);
    if (month < 1 || month > 12 || date.month != month || date.day != day) {
      return (null, const NationalIdBadDate());
    }
    final int place = int.parse(id.substring(7, 9));
    if (!_places.contains(place)) {
      return (null, const NationalIdBadPlace());
    }
    return (
      EgyptianIdInfo(
        birthDate: date,
        isMale: int.parse(id[12]).isOdd,
        governorate: id.substring(7, 9),
      ),
      null,
    );
  }
}

abstract class NationalIdCheck {
  /// Western digits, no spaces or dashes, upper case.
  static String normalise(String raw) {
    final StringBuffer b = StringBuffer();
    for (final int c in raw.runes) {
      if (c >= 0x0660 && c <= 0x0669) {
        b.writeCharCode(0x30 + c - 0x0660);
      } else if (c >= 0x06F0 && c <= 0x06F9) {
        b.writeCharCode(0x30 + c - 0x06F0);
      } else {
        b.writeCharCode(c);
      }
    }
    return b.toString().replaceAll(RegExp(r'[\s\-]'), '').toUpperCase();
  }

  /// [mode] never changes the result; callers use it to block or only warn.
  static NationalIdResult check(String raw, NationalIdRule rule, NationalIdMode mode) {
    final String id = normalise(raw);
    if (id.isEmpty) {
      return const NationalIdEmpty();
    }
    if (rule.length != null && id.length != rule.length) {
      return const NationalIdBadShape();
    }
    if (!RegExp(rule.pattern).hasMatch(id)) {
      return const NationalIdBadShape();
    }
    EgyptianIdInfo? info;
    if (rule.derives == 'eg') {
      final (EgyptianIdInfo? i, NationalIdResult? fail) = EgyptianId._decode(id);
      if (fail != null) {
        return fail;
      }
      info = i;
    }
    if (rule.checksum == 'luhn' && !_luhn(id)) {
      return const NationalIdBadChecksum();
    }
    if (rule.checksum == 'kw_mod11' && !_kwMod11(id)) {
      return const NationalIdBadChecksum();
    }
    return NationalIdOk(id, info);
  }

  static bool _luhn(String id) {
    int sum = 0;
    bool dbl = false;
    for (int i = id.length - 1; i >= 0; i--) {
      int d = int.parse(id[i]);
      if (dbl) {
        d *= 2;
        if (d > 9) {
          d -= 9;
        }
      }
      sum += d;
      dbl = !dbl;
    }
    return sum % 10 == 0;
  }

  static bool _kwMod11(String id) {
    if (id.length != 12) {
      return false;
    }
    const List<int> w = <int>[2, 1, 6, 3, 7, 9, 10, 5, 8, 4, 2];
    int sum = 0;
    for (int i = 0; i < 11; i++) {
      sum += int.parse(id[i]) * w[i];
    }
    int check = 11 - (sum % 11);
    if (check == 10) {
      return false;
    }
    if (check == 11) {
      check = 0;
    }
    return check == int.parse(id[11]);
  }
}
