import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/setup_branches_strings.dart';

/// The Dart copy of `manage_branch`'s checks (contracts/domain-contract.md "BranchRules"), for instant
/// feedback. The server checks the same limits again.
abstract class BranchRules {
  static const int nameMin = 2;
  static const int nameMax = 60;
  static const int addressMax = 200;

  static final RegExp _code = RegExp(r'^[A-Z]{2,4}$');
  static final RegExp _phone = RegExp(r'^\+?[0-9]{8,15}$');
  static final RegExp _phoneNoise = RegExp(r'[\s-]');
  static final RegExp _latinLetter = RegExp(r'^[A-Z]$');

  /// Field names of [validate]'s failures.
  static const String fieldName = 'name';
  static const String fieldCode = 'code';
  static const String fieldPhone = 'phone';
  static const String fieldAddress = 'address';

  /// Words that say "branch" or "clinic" and never make the code.
  static const Set<String> _skip = <String>{
    'فرع',
    'عيادة',
    'عياده',
    'عيادات',
    'مركز',
    'مجمع',
    'branch',
    'clinic',
    'clinics',
    'center',
    'centre',
    'the',
  };

  static const Map<String, String> _latin = <String, String>{
    'ا': 'A', 'أ': 'A', 'إ': 'A', 'آ': 'A', 'ى': 'A', 'ع': 'A', //
    'ب': 'B', 'ت': 'T', 'ث': 'T', 'ط': 'T', 'ج': 'G', 'غ': 'G', //
    'ح': 'H', 'ه': 'H', 'خ': 'K', 'ك': 'K', 'د': 'D', 'ض': 'D', //
    'ذ': 'Z', 'ز': 'Z', 'ظ': 'Z', 'ر': 'R', 'س': 'S', 'ش': 'S', 'ص': 'S', //
    'ف': 'F', 'ق': 'Q', 'ل': 'L', 'م': 'M', 'ن': 'N', //
    'و': 'W', 'ؤ': 'W', 'ي': 'Y', 'ئ': 'Y', 'ة': 'A',
  };

  static const String _vowels = 'AEIOUWY';

  /// The phone as it is sent: spaces and dashes removed.
  static String cleanPhone(String phone) => phone.replaceAll(_phoneNoise, '');

  /// 2–4 Latin capitals from [name], never one of [takenCodes]: the initials of up to three words,
  /// or for one word its first letter and the consonants after it. Falls back to `BR`, `BRA`, `BRB`, ….
  static String suggestCode(String name, Iterable<String> takenCodes) {
    final Set<String> taken = takenCodes.map((String c) => c.toUpperCase()).toSet();
    final List<String> words = _words(name);
    final String base = words.length >= 2
        ? words.take(3).map((String w) => w[0]).join()
        : _oneWord(words.isEmpty ? '' : words.first);
    final List<String> candidates = <String>[
      if (base.length >= 2) base,
      if (base.length >= 2)
        for (int i = 0; i < 26 && base.length < 4; i++) base + String.fromCharCode(65 + i),
      'BR',
      for (int i = 0; i < 26; i++) 'BR${String.fromCharCode(65 + i)}',
      for (int i = 0; i < 26; i++)
        for (int j = 0; j < 26; j++)
          'BR${String.fromCharCode(65 + i)}${String.fromCharCode(65 + j)}',
    ];
    return candidates.firstWhere((String c) => !taken.contains(c), orElse: () => 'BR');
  }

  /// The transliterated words of [name] that can make a code (Latin capitals only).
  static List<String> _words(String name) {
    final List<String> out = <String>[];
    for (final String raw in name.trim().split(RegExp(r'\s+'))) {
      String w = raw.toLowerCase();
      if (w.isEmpty || _skip.contains(w)) {
        continue;
      }
      if (w.startsWith('ال') && w.length > 3) {
        w = w.substring(2);
      }
      if (_skip.contains(w)) {
        continue;
      }
      final StringBuffer b = StringBuffer();
      for (final int rune in w.runes) {
        final String ch = String.fromCharCode(rune);
        final String up = ch.toUpperCase();
        if (_latinLetter.hasMatch(up)) {
          b.write(up);
        } else if (_latin.containsKey(ch)) {
          b.write(_latin[ch]);
        }
      }
      if (b.isNotEmpty) {
        out.add(b.toString());
      }
    }
    return out;
  }

  /// First letter, then the consonants after it, up to three letters; padded from the word itself.
  static String _oneWord(String w) {
    if (w.isEmpty) {
      return '';
    }
    final StringBuffer b = StringBuffer(w[0]);
    for (int i = 1; i < w.length && b.length < 3; i++) {
      if (!_vowels.contains(w[i]) && w[i] != b.toString()[b.length - 1]) {
        b.write(w[i]);
      }
    }
    String code = b.toString();
    for (int i = 1; i < w.length && code.length < 2; i++) {
      code += w[i];
    }
    return code;
  }

  /// The first limit the branch breaks, or null when it can be saved. [phone] and [address] may be
  /// empty.
  static ValidationFailure? validate({
    required String name,
    required String code,
    String phone = '',
    String address = '',
  }) {
    final int n = name.trim().length;
    if (n < nameMin || n > nameMax) {
      return const ValidationFailure(field: fieldName, messageKey: SetupBranchesStrings.errName);
    }
    if (!_code.hasMatch(code.trim())) {
      return const ValidationFailure(field: fieldCode, messageKey: SetupBranchesStrings.errCode);
    }
    final String p = cleanPhone(phone.trim());
    if (p.isNotEmpty && !_phone.hasMatch(p)) {
      return const ValidationFailure(field: fieldPhone, messageKey: SetupBranchesStrings.errPhone);
    }
    if (address.trim().length > addressMax) {
      return const ValidationFailure(
        field: fieldAddress,
        messageKey: SetupBranchesStrings.errAddress,
      );
    }
    return null;
  }

  /// The code can change only until the first numbered row exists in the branch.
  static bool canChangeCode(DateTime? lockedAt) => lockedAt == null;

  /// A branch can be turned off only while another one stays active.
  static bool canTurnOff(int activeCount) => activeCount > 1;
}
