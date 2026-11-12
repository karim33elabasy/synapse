/// A server answer can only be logged or stored for support when it is a short code
/// (`not_allowed`, `42501`). Anything longer or with other characters could hold patient data
/// (a Postgres message can quote the values of a row), so it is replaced by `other`.
String safeServerCode(String? raw) {
  final String code = (raw ?? '').trim();
  return RegExp(r'^[A-Za-z0-9_.-]{1,40}$').hasMatch(code) ? code : 'other';
}
