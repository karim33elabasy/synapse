/// A tooth number (FDI: permanent 11–48, primary 51–85) or a body part written in words, 1–40
/// characters (data-model §5).
abstract class ToothSite {
  static bool isValid(String? text) {
    final String t = (text ?? '').trim();
    return t.isNotEmpty && t.length <= 40;
  }

  static final RegExp _fdi = RegExp(r'^(?:[1-4][1-8]|[5-8][1-5])$');

  /// True for an FDI tooth number such as `36` or `54`.
  static bool isTooth(String text) => _fdi.hasMatch(text.trim());
}

abstract class MostUsed {
  /// Items ordered by how often [counts] says the doctor used them, most first; ties and items
  /// never used follow [catalogOrder]. Only ids in [catalogOrder] are returned.
  static List<String> rank(Map<String, int> counts, List<String> catalogOrder) {
    final Map<String, int> position = <String, int>{
      for (int i = 0; i < catalogOrder.length; i++) catalogOrder[i]: i,
    };
    final List<String> ids = List<String>.of(catalogOrder);
    ids.sort((String a, String b) {
      final int byCount = (counts[b] ?? 0).compareTo(counts[a] ?? 0);
      return byCount != 0 ? byCount : position[a]!.compareTo(position[b]!);
    });
    return ids;
  }
}
