import 'package:easy_localization/easy_localization.dart';

/// A sentence with a count in it, in the plural form the language needs (English one / other; Arabic zero,
/// one, two, few, many, other). The count is the first `{}`; [args] lists every `{}` when there are more.
/// Where no translations are loaded (a widget test without them) it returns the key, as `tr()` does.
extension CountedText on String {
  String counted(num n, {List<String>? args}) {
    try {
      return plural(this, n, args: args);
    } on Error {
      return this;
    }
  }
}
