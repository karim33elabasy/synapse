import 'package:equatable/equatable.dart';

/// The things a clinic needs before its first working day. Each one is done or not, read live.
enum SetupStep {
  region,
  services,
  doctors,
  hours,
  prices,
  workStyle,
  money,
  staff,
  firstBooking;

  /// Steps a clinic can work without: they never count as "still missing".
  bool get optional => this == SetupStep.staff || this == SetupStep.firstBooking;

  /// Steps that start with a recommended setting: the owner finishes them by pressing Next.
  bool get hasDefault =>
      this == SetupStep.region || this == SetupStep.workStyle || this == SetupStep.money;
}

/// The pages of the setup guide, in the order the owner walks them. One plain question per page.
enum SetupPage {
  basics(<SetupStep>[SetupStep.region]),
  specialties(<SetupStep>[SetupStep.services]),
  doctors(<SetupStep>[SetupStep.doctors, SetupStep.hours]),
  prices(<SetupStep>[SetupStep.prices]),
  work(<SetupStep>[SetupStep.workStyle]),
  money(<SetupStep>[SetupStep.money]),
  staff(<SetupStep>[SetupStep.staff]),
  finish(<SetupStep>[SetupStep.firstBooking]);

  const SetupPage(this.steps);

  /// What this page gets done.
  final List<SetupStep> steps;

  /// The owner can finish this page by pressing Next: its recommended setting is already chosen.
  bool get hasDefault => steps.any((SetupStep s) => s.hasDefault);

  static SetupPage? byName(String? name) {
    for (final SetupPage p in SetupPage.values) {
      if (p.name == name) {
        return p;
      }
    }
    return null;
  }
}

/// What the member working now may set up. A page they may not change is not shown.
class SetupAccess extends Equatable {
  const SetupAccess({
    this.clinic = true,
    this.catalog = true,
    this.doctors = true,
    this.booking = true,
    this.staff = true,
    this.book = true,
  });

  /// `settings.clinic`: country and time, the visit fee, payments and cash.
  final bool clinic;

  /// `catalog.manage`: specialties, services and prices.
  final bool catalog;

  /// `doctors.manage`: doctors and their working hours.
  final bool doctors;

  /// `booking.settings`: who records the visit and how patients book.
  final bool booking;

  /// `staff.manage`: adding the receptionist.
  final bool staff;

  /// `appointments.manage`: booking the first appointment.
  final bool book;

  bool allows(SetupPage page) => switch (page) {
    SetupPage.basics || SetupPage.money => clinic,
    SetupPage.specialties || SetupPage.prices => catalog,
    SetupPage.doctors => doctors,
    SetupPage.work => clinic || booking,
    SetupPage.staff => staff,
    SetupPage.finish => true,
  };

  /// The pages this member walks, in order. The last one is always the summary.
  List<SetupPage> get pages => <SetupPage>[
    for (final SetupPage p in SetupPage.values)
      if (allows(p)) p,
  ];

  @override
  List<Object?> get props => <Object?>[clinic, catalog, doctors, booking, staff, book];
}

/// How far the clinic's first setup has come (the setup guide), read live from this PC.
class SetupStatus extends Equatable {
  const SetupStatus({
    required this.regionSaved,
    required this.services,
    required this.unpriced,
    required this.doctors,
    required this.doctorsWithoutHours,
    required this.staff,
    required this.bookings,
    required this.dismissed,
    this.moneySaved = false,
    this.confirmed = const <SetupStep>{},
    this.page,
  });

  final bool regionSaved;
  final int services;
  final int unpriced;
  final int doctors;
  final int doctorsWithoutHours;
  final int staff;
  final int bookings;

  /// The owner chose "Skip for now" on this PC.
  final bool dismissed;

  /// The owner saved something in Settings → Money and receipts.
  final bool moneySaved;

  /// Steps the owner accepted as they are by pressing Next (the recommended setting). Kept on this PC.
  final Set<SetupStep> confirmed;

  /// The page the owner was on last, so the guide opens where they left off. Kept on this PC.
  final SetupPage? page;

  bool isDone(SetupStep s) => switch (s) {
    SetupStep.region => regionSaved || confirmed.contains(s),
    SetupStep.services => services > 0,
    SetupStep.prices => services > 0 && unpriced == 0,
    SetupStep.doctors => doctors > 0,
    SetupStep.hours => doctors > 0 && doctorsWithoutHours == 0,
    SetupStep.workStyle => confirmed.contains(s),
    SetupStep.staff => staff > 1,
    SetupStep.money => moneySaved || confirmed.contains(s),
    SetupStep.firstBooking => bookings > 0,
  };

  bool isPageDone(SetupPage p) => p.steps.every(isDone);

  int get doneCount => SetupStep.values.where(isDone).length;

  bool get complete => doneCount == SetupStep.values.length;

  /// The pages in [pages] that still need the owner: a step that is not optional is not done.
  List<SetupPage> missing(List<SetupPage> pages) => <SetupPage>[
    for (final SetupPage p in pages)
      if (p.steps.any((SetupStep s) => !s.optional && !isDone(s))) p,
  ];

  /// Where "Continue setup" goes: the page the owner left, or the one after it when that page is
  /// finished, so coming back from a settings screen lands on the next question.
  SetupPage resume(List<SetupPage> pages) {
    if (pages.isEmpty) {
      return SetupPage.finish;
    }
    final int at = page == null ? -1 : pages.indexOf(page!);
    if (at < 0) {
      return pages.first;
    }
    final SetupPage here = pages[at];
    if (here != SetupPage.finish && !here.hasDefault && isPageDone(here) && at + 1 < pages.length) {
      return pages[at + 1];
    }
    return here;
  }

  @override
  List<Object?> get props => <Object?>[
    regionSaved,
    services,
    unpriced,
    doctors,
    doctorsWithoutHours,
    staff,
    bookings,
    dismissed,
    moneySaved,
    (confirmed.map((SetupStep s) => s.name).toList()..sort()).join(','),
    page,
  ];
}
