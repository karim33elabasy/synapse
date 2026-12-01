import 'package:equatable/equatable.dart';
import 'package:synapse/features/sites/domain/entities/site_growth.dart';

/// A language the website can be written in (`site_languages`).
class SiteLanguage extends Equatable {
  const SiteLanguage({required this.code, required this.dir, required this.name});

  final String code;
  final String dir;
  final String name;

  @override
  List<Object?> get props => <Object?>[code, dir, name];
}

/// A ready-made design (`site_templates_list`): its [names] and short [descriptions] per language code.
class SiteTemplate extends Equatable {
  const SiteTemplate({
    required this.key,
    required this.names,
    required this.kind,
    this.descriptions = const <String, String>{},
  });

  final String key;
  final Map<String, String> names;
  final String kind;
  final Map<String, String> descriptions;

  /// The name in [lang], else English, else the key.
  String nameIn(String lang) => names[lang] ?? names['en'] ?? key;

  /// The server's one line about the design in [lang]; null when it has none in that language.
  String? descriptionIn(String lang) {
    final String? d = descriptions[lang];
    return d == null || d.trim().isEmpty ? null : d;
  }

  @override
  List<Object?> get props => <Object?>[key, names, kind, descriptions];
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

/// The last 30 days: visits, form opens, form requests and new leads they made; and this month's requests
/// against the monthly [cap] (null: no cap).
class SiteNumbers extends Equatable {
  const SiteNumbers({
    this.visits = 0,
    this.formOpens = 0,
    this.requests = 0,
    this.leads = 0,
    this.monthRequests = 0,
    this.cap,
  });

  final int visits;
  final int formOpens;
  final int requests;
  final int leads;

  /// Requests since the first of this month in the clinic's time zone (what the cap counts).
  final int monthRequests;
  final int? cap;

  /// This month's share of the cap, 0 … 1; null without a cap.
  double? get capShare => cap == null
      ? null
      : cap! <= 0
      ? 1
      : (monthRequests / cap!).clamp(0, 1).toDouble();

  @override
  List<Object?> get props => <Object?>[visits, formOpens, requests, leads, monthRequests, cap];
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

/// What is left of the editor's AI writing help (`sites-ai` `quota`): per day and per month for the clinic.
class SiteAiQuota extends Equatable {
  const SiteAiQuota({
    required this.dayUsed,
    required this.dayMax,
    required this.monthUsed,
    required this.monthMax,
    required this.left,
  });

  final int dayUsed;
  final int dayMax;
  final int monthUsed;
  final int monthMax;

  /// How many more can be used today (the smaller of what is left of the day and of the month).
  final int left;

  @override
  List<Object?> get props => <Object?>[dayUsed, dayMax, monthUsed, monthMax, left];
}

/// How many doctors the clinic offers online (`site_get().online_booking`): in all, and by the way they take it.
class OnlineBookingCount extends Equatable {
  const OnlineBookingCount({this.doctors = 0, this.instant = 0, this.request = 0});

  final int doctors;
  final int instant;
  final int request;

  @override
  List<Object?> get props => <Object?>[doctors, instant, request];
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
    this.pages = const <SitePage>[],
    this.onlineBooking = const OnlineBookingCount(),
  });

  final Site? site;
  final List<SiteLanguage> languages;
  final List<SiteTemplate> templates;
  final bool canEdit;
  final bool canPublish;
  final DateTime? asOf;

  /// The pages of the website (a second version of a landing page is among them).
  final List<SitePage> pages;

  /// The doctors offered online, from the server's count.
  final OnlineBookingCount onlineBooking;

  /// Some page of the website holds the Online booking section.
  bool get hasBookingSection => pages.any((SitePage p) => p.hasBooking);

  SiteOverview asOfTime(DateTime t) => SiteOverview(
    site: site,
    languages: languages,
    templates: templates,
    canEdit: canEdit,
    canPublish: canPublish,
    asOf: t,
    pages: pages,
    onlineBooking: onlineBooking,
  );

  @override
  List<Object?> get props => <Object?>[
    site,
    languages,
    templates,
    canEdit,
    canPublish,
    asOf,
    pages,
    onlineBooking,
  ];
}

/// The answer of the Worker to publish and roll back.
class SitePublished extends Equatable {
  const SitePublished({required this.number, required this.url});

  final int number;
  final String url;

  @override
  List<Object?> get props => <Object?>[number, url];
}
