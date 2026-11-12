/// Constants of the sign-in scheme (specs/002 research R2, R12).
///
/// Staff never type an email: a sign-in name maps to an internal address that is never
/// shown and never receives mail. If the Auth server refuses the `.invalid` domain, change
/// [staffEmailDomain] here and in `supabase/functions/staff-admin/index.ts` together.
abstract class AuthConstants {
  static const String staffEmailDomain = 'staff.synapse.invalid';

  /// Prefix of the secure-store keys holding a member's saved session: `session.<member id>`.
  static const String sessionKeyPrefix = 'session.';

  static String sessionKey(String memberId) => '$sessionKeyPrefix$memberId';

  /// The internal address for [signInName]: lower-cased and trimmed.
  static String emailForSignInName(String signInName) =>
      '${signInName.trim().toLowerCase()}@$staffEmailDomain';
}
