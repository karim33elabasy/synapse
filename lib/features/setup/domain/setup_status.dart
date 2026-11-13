import 'package:equatable/equatable.dart';

enum SetupStep { region, services, prices, doctors, hours, staff, money, firstBooking }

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

  bool isDone(SetupStep s) => switch (s) {
    SetupStep.region => regionSaved,
    SetupStep.services => services > 0,
    SetupStep.prices => services > 0 && unpriced == 0,
    SetupStep.doctors => doctors > 0,
    SetupStep.hours => doctors > 0 && doctorsWithoutHours == 0,
    SetupStep.staff => staff > 1,
    SetupStep.money => moneySaved,
    SetupStep.firstBooking => bookings > 0,
  };

  int get doneCount => SetupStep.values.where(isDone).length;

  bool get complete => doneCount == SetupStep.values.length;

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
  ];
}
