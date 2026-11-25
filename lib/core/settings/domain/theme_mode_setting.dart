enum ThemeModeSetting {
  light('light'),
  dark('dark');

  const ThemeModeSetting(this.value);

  /// Stored text code. Never store the enum name or index.
  final String value;

  static ThemeModeSetting fromValue(String? value) {
    // Dark unless the PC chose light: a missing or unknown value opens dark (specs/020, decision 1).
    return value == 'light' ? ThemeModeSetting.light : ThemeModeSetting.dark;
  }
}
