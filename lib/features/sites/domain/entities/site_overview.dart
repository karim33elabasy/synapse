import 'package:equatable/equatable.dart';

/// A language the website can be written in (`site_languages`).
class SiteLanguage extends Equatable {
  const SiteLanguage({required this.code, required this.dir, required this.name});

  final String code;
  final String dir;
  final String name;

  @override
  List<Object?> get props => <Object?>[code, dir, name];
}

/// A ready-made design (`site_templates_list`): its [names] per language code.
class SiteTemplate extends Equatable {
  const SiteTemplate({required this.key, required this.names, required this.kind});

  final String key;
  final Map<String, String> names;
  final String kind;

  /// The name in [lang], else English, else the key.
  String nameIn(String lang) => names[lang] ?? names['en'] ?? key;

  @override
  List<Object?> get props => <Object?>[key, names, kind];
}

/// A published version of the website, newest first.
class SiteVersion extends Equatable {
  const SiteVersion({required this.number, this.publishedAt, this.by});

  final int number;
  final DateTime? publishedAt;
  final String? by;

  @override
  List<Object?> get props => <Object?>[number, publishedAt, by];
}

enum SiteState { draft, live, takenDown }

enum SiteFormState { open, closedCap, closedAdmin }

/// The last 30 days: visits, form requests and new leads they made.
class SiteNumbers extends Equatable {
  const SiteNumbers({this.visits = 0, this.requests = 0, this.leads = 0});

  final int visits;
  final int requests;
  final int leads;

  @override
  List<Object?> get props => <Object?>[visits, requests, leads];
}

/// The clinic's website as `site_get` reports it.
class Site extends Equatable {
  const Site({
    required this.subdomain,
    required this.url,
    required this.templateKey,
    required this.defaultLang,
    required this.extraLangs,
    required this.state,
    required this.formState,
    required this.liveVersion,
    required this.versions,
    required this.numbers,
    required this.behindData,
    required this.behindDraft,
  });

  final String subdomain;
  final String url;
  final String? templateKey;
  final String defaultLang;
  final List<String> extraLangs;
  final SiteState state;
  final SiteFormState formState;

  /// The number of the version visitors see; null before the first publish.
  final int? liveVersion;
  final List<SiteVersion> versions;
  final SiteNumbers numbers;

  /// The clinic's data (doctors, services, hours) changed since the live version.
  final bool behindData;

  /// A draft page changed since the live version.
  final bool behindDraft;

  List<String> get languageCodes => <String>[defaultLang, ...extraLangs];

  @override
  List<Object?> get props => <Object?>[
    subdomain,
    url,
    templateKey,
    defaultLang,
    extraLangs,
    state,
    formState,
    liveVersion,
    versions,
    numbers,
    behindData,
    behindDraft,
  ];
}

/// What the Websites screen shows: [site] is null while the clinic has none. [asOf] is set when this is
/// the last list loaded, shown because the PC could not reach the server now.
class SiteOverview extends Equatable {
  const SiteOverview({
    required this.site,
    required this.languages,
    required this.templates,
    required this.canEdit,
    required this.canPublish,
    this.asOf,
  });

  final Site? site;
  final List<SiteLanguage> languages;
  final List<SiteTemplate> templates;
  final bool canEdit;
  final bool canPublish;
  final DateTime? asOf;

  SiteOverview asOfTime(DateTime t) => SiteOverview(
    site: site,
    languages: languages,
    templates: templates,
    canEdit: canEdit,
    canPublish: canPublish,
    asOf: t,
  );

  @override
  List<Object?> get props => <Object?>[site, languages, templates, canEdit, canPublish, asOf];
}

/// The answer of the Worker to publish and roll back.
class SitePublished extends Equatable {
  const SitePublished({required this.number, required this.url});

  final int number;
  final String url;

  @override
  List<Object?> get props => <Object?>[number, url];
}
