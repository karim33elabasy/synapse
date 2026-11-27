/// The words a message uses to address a person (review A item 12), for `{{salutation}}` and `{{please}}`.
/// Known gender: «أستاذ/أستاذة …», «اتفضل/اتفضلي»; unknown keeps the neutral «حضرتك» wording.
/// The server's copy is `_engine_values` (migration 20270225100200); both use the same words.
abstract final class GenderedWords {
  static String salutation({
    required String? gender,
    required String firstName,
    String lang = 'ar',
  }) {
    final String first = firstName.trim();
    if (lang == 'en') {
      return switch (gender) {
        'male' => first.isEmpty ? 'Sir' : 'Mr $first',
        'female' => first.isEmpty ? 'Madam' : 'Ms $first',
        _ => first,
      };
    }
    return switch (gender) {
      'male' => first.isEmpty ? 'حضرتك' : 'أستاذ $first',
      'female' => first.isEmpty ? 'حضرتك' : 'أستاذة $first',
      _ => 'حضرتك',
    };
  }

  static String please({required String? gender, String lang = 'ar'}) {
    if (lang == 'en') {
      return 'please';
    }
    return switch (gender) {
      'male' => 'اتفضل',
      'female' => 'اتفضلي',
      _ => 'اتفضل حضرتك',
    };
  }
}
