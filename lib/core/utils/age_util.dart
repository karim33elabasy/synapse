/// Ages and estimated birth dates (data-model.md, "Age entry").
abstract class AgeUtil {
  /// An age of N years is stored as 1 July of (current year - N).
  static DateTime birthDateFromAge(int years, DateTime now) =>
      DateTime.utc(now.year - years, 7);

  static int ageFrom(DateTime birthDate, DateTime now) {
    int age = now.year - birthDate.year;
    if (now.month < birthDate.month ||
        (now.month == birthDate.month && now.day < birthDate.day)) {
      age--;
    }
    return age < 0 ? 0 : age;
  }

  /// `YYYY-MM-DD`, the stored form of a business date.
  static String toDateText(DateTime d) {
    return '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
  }

  static DateTime? parseDateText(String? text) {
    if (text == null || text.isEmpty) {
      return null;
    }
    final DateTime? d = DateTime.tryParse(text);
    return d == null ? null : DateTime.utc(d.year, d.month, d.day);
  }
}
