import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/patients/domain/entities/patient_filter.dart';
import 'package:synapse/features/patients/domain/entities/ready_list.dart';
import 'package:synapse/features/patients/domain/usecases/lead_usecases.dart';
import 'package:synapse/features/patients/domain/usecases/patient_filter_usecases.dart';

/// The views saved on this PC, and the filter sheet's choices once loaded.
class PatientViewsState {
  const PatientViewsState({
    this.views = const <SavedPatientView>[],
    this.options,
    this.leadCount = 0,
    this.readyCounts = const <ReadyList, int>{},
  });

  final List<SavedPatientView> views;

  /// Null until the sheet asked for them.
  final PatientFilterOptions? options;

  /// Leads on this PC: the built-in "Leads" view shows when there are some (specs/016 T033).
  final int leadCount;

  /// How many people each ready list holds (specs/016 T041); a list shows when it has some.
  final Map<ReadyList, int> readyCounts;

  PatientViewsState copyWith({
    List<SavedPatientView>? views,
    PatientFilterOptions? options,
    int? leadCount,
    Map<ReadyList, int>? readyCounts,
  }) => PatientViewsState(
    views: views ?? this.views,
    options: options ?? this.options,
    leadCount: leadCount ?? this.leadCount,
    readyCounts: readyCounts ?? this.readyCounts,
  );
}

/// Saved views ("Didn't come back in 6 months") and the filter choices of the Patients tab.
class PatientViewsCubit extends Cubit<PatientViewsState> {
  PatientViewsCubit({
    required this.watchViewsUsecase,
    required this.saveViewsUsecase,
    required this.loadOptionsUsecase,
    this.watchLeadCountUsecase,
    this.watchReadyCountsUsecase,
  }) : super(const PatientViewsState());

  final WatchSavedPatientViewsUsecase watchViewsUsecase;
  final SavePatientViewsUsecase saveViewsUsecase;
  final LoadPatientFilterOptionsUsecase loadOptionsUsecase;

  /// Null where leads are not set up (the "Leads" view then never shows).
  final WatchLeadCountUsecase? watchLeadCountUsecase;
  StreamSubscription<Either<Failure, int>>? _leads;

  /// Null where the ready lists are not set up (they then never show).
  final WatchReadyCountsUsecase? watchReadyCountsUsecase;
  StreamSubscription<Either<Failure, Map<ReadyList, int>>>? _ready;

  /// Longest view name.
  static const int maxName = 40;

  StreamSubscription<Either<Failure, List<SavedPatientView>>>? _sub;

  void start() {
    _sub ??= watchViewsUsecase(params: const NoParams())
        .listen((Either<Failure, List<SavedPatientView>> r) {
          if (!isClosed) {
            r.fold((_) {}, (List<SavedPatientView> v) => emit(state.copyWith(views: v)));
          }
        });
    _leads ??= watchLeadCountUsecase?.call(params: const NoParams()).listen((
      Either<Failure, int> r,
    ) {
      if (!isClosed) {
        r.fold((_) {}, (int n) => emit(state.copyWith(leadCount: n)));
      }
    });
    _ready ??= watchReadyCountsUsecase?.call(params: const NoParams()).listen((
      Either<Failure, Map<ReadyList, int>> r,
    ) {
      if (!isClosed) {
        r.fold((_) {}, (Map<ReadyList, int> n) => emit(state.copyWith(readyCounts: n)));
      }
    });
  }

  /// Reads the choices again (a new doctor or flag may have arrived since).
  Future<PatientFilterOptions> loadOptions() async {
    final PatientFilterOptions o = (await loadOptionsUsecase(params: const NoParams()))
        .getOrElse(() => state.options ?? const PatientFilterOptions());
    if (!isClosed) {
      emit(state.copyWith(options: o));
    }
    return o;
  }

  /// Saves [filter] and [sort] under [name]; the same name replaces that view.
  /// Returns an error string key, or null when saved.
  Future<String?> save(String name, PatientFilter filter, PatientSort sort) async {
    final String n = name.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (n.isEmpty || n.length > maxName) {
      return PatientsStrings.viewNameBad;
    }
    final List<SavedPatientView> next = <SavedPatientView>[
      for (final SavedPatientView v in state.views)
        if (v.name.toLowerCase() != n.toLowerCase()) v,
      SavedPatientView(
        id: '${DateTime.now().microsecondsSinceEpoch}',
        name: n,
        filter: filter,
        sort: sort,
      ),
    ];
    return (await saveViewsUsecase(params: next)).fold((Failure f) => f.messageKey, (_) => null);
  }

  Future<String?> delete(String id) async {
    final List<SavedPatientView> next = <SavedPatientView>[
      for (final SavedPatientView v in state.views)
        if (v.id != id) v,
    ];
    return (await saveViewsUsecase(params: next)).fold((Failure f) => f.messageKey, (_) => null);
  }

  @override
  Future<void> close() {
    _sub?.cancel();
    _leads?.cancel();
    _ready?.cancel();
    return super.close();
  }
}
