import 'package:equatable/equatable.dart';
import 'package:synapse/features/setup/domain/clinic_kind.dart';

/// The pages of the setup guide, in the order the owner walks them (Master Plan §7.1). One plain
/// question per page.
enum SetupPage {
  identity('identity'),
  branches('branches'),
  specialties('specialties'),
  prices('prices'),
  doctors('doctors'),
  bookingStyle('booking_style'),
  money('money'),
  staff('staff'),
  finish('finish');

  const SetupPage(this.wire);

  /// The name stored in `settings.setup.accepted`, on this PC and in `?page=`.
  final String wire;

  /// A clinic can work without it: it never counts as "still missing".
  bool get required => this != SetupPage.staff && this != SetupPage.finish;

  /// It starts with a recommended setting: the owner finishes it by pressing Next.
  bool get hasDefault =>
      this == SetupPage.identity || this == SetupPage.bookingStyle || this == SetupPage.money;

  /// Reads a page name, including the names of the earlier guide (`basics`, `work`) so a PC
  /// upgraded mid-setup resumes on the right page.
  static SetupPage? byName(String? name) {
    switch (name) {
      case null:
        return null;
      case 'basics':
        return SetupPage.identity;
      case 'work':
        return SetupPage.bookingStyle;
      case 'bookingStyle':
        return SetupPage.bookingStyle;
    }
    for (final SetupPage p in SetupPage.values) {
      if (p.wire == name || p.name == name) {
        return p;
      }
    }
    return null;
  }
}

/// What the member working now may set up. A page they may not change is not shown; the summary
/// names it as left for someone with permission.
class SetupAccess extends Equatable {
  const SetupAccess({
    this.clinic = true,
    this.catalog = true,
    this.doctors = true,
    this.booking = true,
    this.staff = true,
    this.book = true,
  });

  /// `settings.clinic`: identity, branches, payments and money.
  final bool clinic;

  /// `catalog.manage`: specialties, services and prices.
  final bool catalog;

  /// `doctors.manage`: doctors and their working hours.
  final bool doctors;

  /// `booking.settings`: how doctors take patients.
  final bool booking;

  /// `staff.manage`: staff and their roles.
  final bool staff;

  /// `appointments.manage`: booking the first appointment.
  final bool book;

  bool allows(SetupPage page) => switch (page) {
    SetupPage.identity || SetupPage.branches || SetupPage.money => clinic,
    SetupPage.specialties || SetupPage.prices => catalog,
    SetupPage.doctors => doctors,
    SetupPage.bookingStyle => booking || clinic,
    SetupPage.staff => staff,
    SetupPage.finish => true,
  };

  /// The pages this member walks, in order. The last one is always the summary.
  List<SetupPage> get pages => <SetupPage>[
    for (final SetupPage p in SetupPage.values)
      if (allows(p)) p,
  ];

  /// Pages hidden from this member ("Owner to finish").
  List<SetupPage> get hidden => <SetupPage>[
    for (final SetupPage p in SetupPage.values)
      if (!allows(p)) p,
  ];

  @override
  List<Object?> get props => <Object?>[clinic, catalog, doctors, booking, staff, book];
}

/// How far the clinic's setup has come, read live. Progress belongs to the clinic
/// (`organizations.settings.setup`); only the page each person was on and "Skip for now" are kept
/// on this PC.
class SetupStatus extends Equatable {
  const SetupStatus({
    this.kind,
    this.accepted = const <SetupPage>{},
    this.finishedAt,
    this.clinicName = '',
    this.clinicPhone = '',
    this.clinicNameEn = '',
    this.clinicAddress = '',
    this.hasLogo = false,
    this.regionSaved = false,
    this.activeBranches = 0,
    this.branchesWithoutCode = 0,
    this.departments = 0,
    this.services = 0,
    this.unpriced = 0,
    this.doctors = 0,
    this.doctorsWithoutHours = 0,
    this.departmentsNeedingStyle = 0,
    this.moneySaved = false,
    this.methodsWithoutDestination = 0,
    this.deskMembers = 0,
    this.staff = 0,
    this.bookings = 0,
    this.dismissed = false,
    this.page,
  });

  /// The answer to "What kind of clinic is this?", or null before it is given.
  final ClinicKind? kind;

  /// Pages whose recommended setting was accepted with Next (clinic-wide).
  final Set<SetupPage> accepted;

  /// The guide is finished: it opens in review mode and never asks to start over.
  final DateTime? finishedAt;

  final String clinicName;
  final String clinicPhone;
  final String clinicNameEn;
  final String clinicAddress;
  final bool hasLogo;

  /// The owner saved Region and calendar (`settings.clock` set).
  final bool regionSaved;

  final int activeBranches;
  final int branchesWithoutCode;

  /// Active departments that have at least one active service.
  final int departments;
  final int services;
  final int unpriced;
  final int doctors;
  final int doctorsWithoutHours;

  /// Departments with active doctors and no booking style of their own or per doctor.
  final int departmentsNeedingStyle;

  /// The owner saved something in Settings › Money.
  final bool moneySaved;

  /// Active non-cash payment methods without a money account.
  final int methodsWithoutDestination;

  /// Active members other than the owner who can book or run the queue.
  final int deskMembers;

  /// All active members, the owner included.
  final int staff;
  final int bookings;

  /// "Skip for now" on this PC.
  final bool dismissed;

  /// The page this person was on last (this PC).
  final SetupPage? page;

  bool get reviewMode => finishedAt != null;

  bool isPageDone(SetupPage p) => switch (p) {
    SetupPage.identity =>
      clinicName.trim().isNotEmpty &&
          clinicPhone.trim().isNotEmpty &&
          (regionSaved || accepted.contains(SetupPage.identity)),
    SetupPage.branches => activeBranches > 0 && branchesWithoutCode == 0,
    SetupPage.specialties => departments > 0,
    SetupPage.prices => services > 0 && unpriced == 0,
    SetupPage.doctors => doctors > 0 && doctorsWithoutHours == 0,
    SetupPage.bookingStyle =>
      accepted.contains(SetupPage.bookingStyle) || (doctors > 0 && departmentsNeedingStyle == 0),
    SetupPage.money =>
      (moneySaved || accepted.contains(SetupPage.money)) && methodsWithoutDestination == 0,
    SetupPage.staff => deskMembers > 0,
    SetupPage.finish => finishedAt != null,
  };

  /// The required pages in [pages] that are not done yet, in order.
  List<SetupPage> missing(List<SetupPage> pages) => <SetupPage>[
    for (final SetupPage p in pages)
      if (p.required && !isPageDone(p)) p,
  ];

  /// Where the bar above every screen sends the owner.
  SetupPage firstMissing(List<SetupPage> pages) {
    final List<SetupPage> m = missing(pages);
    return m.isEmpty ? SetupPage.finish : m.first;
  }

  /// Where the guide opens: the page this person left, or the one after it when that page is now
  /// done (coming back from a settings screen lands on the next question).
  SetupPage resume(List<SetupPage> pages) {
    if (pages.isEmpty) {
      return SetupPage.finish;
    }
    final int at = page == null ? -1 : pages.indexOf(page!);
    if (at < 0) {
      return firstMissing(pages);
    }
    final SetupPage here = pages[at];
    if (here != SetupPage.finish && !here.hasDefault && isPageDone(here) && at + 1 < pages.length) {
      return pages[at + 1];
    }
    return here;
  }

  /// The clinic already works without having finished the guide (a clinic set up before it).
  bool get looksMigrated => finishedAt == null && services > 0 && doctors > 0 && bookings > 0;

  @override
  List<Object?> get props => <Object?>[
    kind,
    (accepted.map((SetupPage s) => s.wire).toList()..sort()).join(','),
    finishedAt,
    clinicName,
    clinicPhone,
    clinicNameEn,
    clinicAddress,
    hasLogo,
    regionSaved,
    activeBranches,
    branchesWithoutCode,
    departments,
    services,
    unpriced,
    doctors,
    doctorsWithoutHours,
    departmentsNeedingStyle,
    moneySaved,
    methodsWithoutDestination,
    deskMembers,
    staff,
    bookings,
    dismissed,
    page,
  ];
}

/// How far the practice run has come: what exists on the practice copy now. A step is done when
/// its count is above the count when practice started.
class PracticeCounts extends Equatable {
  const PracticeCounts({
    this.patients = 0,
    this.bookings = 0,
    this.tickets = 0,
    this.called = 0,
    this.visits = 0,
    this.payments = 0,
  });

  final int patients;
  final int bookings;
  final int tickets;
  final int called;
  final int visits;
  final int payments;

  List<int> get values => <int>[patients, bookings, tickets, called, visits, payments];

  @override
  List<Object?> get props => values;
}
