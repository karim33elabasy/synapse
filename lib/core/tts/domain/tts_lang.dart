/// A language the announcer can speak.
enum TtsLang {
  ar('ar'),
  en('en');

  const TtsLang(this.value);
  final String value;

  static TtsLang of(Object? v) =>
      TtsLang.values.firstWhere((TtsLang l) => l.value == v, orElse: () => ar);
}
