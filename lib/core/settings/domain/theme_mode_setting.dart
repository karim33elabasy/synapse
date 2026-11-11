enum ThemeModeSetting {
  light('light'),
  dark('dark');

  const ThemeModeSetting(this.value);

  /// Stored text code. Never store the enum name or index.
  final String value;

  static ThemeModeSetting fromValue(String? value) {
    return value == 'dark' ? ThemeModeSetting.dark : ThemeModeSetting.light;
  }
}
