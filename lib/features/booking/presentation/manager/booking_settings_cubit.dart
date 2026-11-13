import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/features/booking/domain/params/booking_params.dart';
import 'package:synapse/features/booking/domain/usecases/booking_usecases.dart';

class BookingSettingsState extends Equatable {
  const BookingSettingsState({
    this.settings,
    this.ownRow = false,
    this.failure,
    this.busy = false,
    this.saved = 0,
  });

  final BookingSettings? settings;

  /// The doctor has settings of their own (else the clinic defaults apply).
  final bool ownRow;
  final Failure? failure;
  final bool busy;
  final int saved;

  BookingSettingsState copyWith({
    BookingSettings? settings,
    bool? ownRow,
    Failure? Function()? failure,
    bool? busy,
    int? saved,
  }) => BookingSettingsState(
    settings: settings ?? this.settings,
    ownRow: ownRow ?? this.ownRow,
    failure: failure != null ? failure() : this.failure,
    busy: busy ?? this.busy,
    saved: saved ?? this.saved,
  );

  @override
  List<Object?> get props => <Object?>[settings, ownRow, failure, busy, saved];
}

/// One doctor's booking settings (specs/004 T056).
class DoctorBookingCubit extends Cubit<BookingSettingsState> {
  DoctorBookingCubit({
    required this.doctorId,
    required this.member,
    required this.watchBookingSettingsUsecase,
    required this.watchHasOwnBookingSettingsUsecase,
    required this.saveBookingSettingsUsecase,
  }) : super(const BookingSettingsState());

  final String doctorId;
  final CurrentMember? member;
  final WatchBookingSettingsUsecase watchBookingSettingsUsecase;
  final WatchHasOwnBookingSettingsUsecase watchHasOwnBookingSettingsUsecase;
  final SaveBookingSettingsUsecase saveBookingSettingsUsecase;

  final List<StreamSubscription<dynamic>> _subs = <StreamSubscription<dynamic>>[];

  void start() {
    _subs
      ..add(
        watchBookingSettingsUsecase(params: doctorId).listen((Either<Failure, BookingSettings> r) {
          if (!isClosed) {
            r.fold(
              (Failure f) => emit(state.copyWith(failure: () => f)),
              (BookingSettings s) => emit(state.copyWith(settings: s)),
            );
          }
        }),
      )
      ..add(
        watchHasOwnBookingSettingsUsecase(params: doctorId).listen((Either<Failure, bool> r) {
          if (!isClosed) {
            r.fold((_) {}, (bool own) => emit(state.copyWith(ownRow: own)));
          }
        }),
      );
  }

  /// Saves [s], or with null returns the doctor to the clinic defaults.
  Future<void> save(BookingSettings? s) async {
    emit(state.copyWith(busy: true, failure: () => null));
    final Either<Failure, Unit> r = await saveBookingSettingsUsecase(
      params: SaveBookingSettingsParams(member: member, doctorId: doctorId, settings: s),
    );
    if (!isClosed) {
      r.fold(
        (Failure f) => emit(state.copyWith(busy: false, failure: () => f)),
        (_) => emit(state.copyWith(busy: false, saved: state.saved + 1)),
      );
    }
  }

  @override
  Future<void> close() async {
    await Future.wait(<Future<void>>[
      for (final StreamSubscription<dynamic> s in _subs) s.cancel(),
    ]);
    return super.close();
  }
}
