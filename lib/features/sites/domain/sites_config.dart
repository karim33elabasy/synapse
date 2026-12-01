/// Where the clinics' websites live (specs/024). The one place the root domain is written in the app; the
/// server holds the same value in `platform_settings.sites.root_domain`.
abstract final class SitesConfig {
  static const String rootDomain = 'bondxtech.com';

  /// What follows the address a member types: `.bondxtech.com`.
  static const String suffix = '.$rootDomain';

  /// `<subdomain>.bondxtech.com`, no scheme.
  static String host(String subdomain) => '$subdomain.$rootDomain';

  /// `https://<subdomain>.bondxtech.com`.
  static String url(String subdomain) => 'https://${host(subdomain)}';

  /// The Worker's admin API of one site (`/_admin/preview`, `/_admin/publish`, `/_admin/rollback`).
  static Uri admin(String subdomain, String action) =>
      Uri.parse('${url(subdomain)}/_admin/$action');

  /// The address rules of the server (`_site_check_subdomain`): 3 to 40 characters, a–z, digits and hyphens,
  /// no hyphen at the start or the end, no double hyphen.
  static final RegExp subdomainPattern = RegExp(r'^[a-z0-9]([a-z0-9-]{1,38})[a-z0-9]$');

  static bool validSubdomain(String s) => subdomainPattern.hasMatch(s) && !s.contains('--');
}
