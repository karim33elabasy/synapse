import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/settings/domain/entities/messages_settings.dart';
import 'package:synapse/features/settings/domain/params/messages_params.dart';
import 'package:synapse/features/settings/domain/usecases/messages_settings_usecases.dart';

class MessagesSettingsState extends Equatable {
  const MessagesSettingsState({
    this.loaded = false,
    this.connection,
    this.noticesOn = true,
    this.busy = false,
    this.failure,
    this.done,
    this.doneCount = 0,
    this.meta = const <MetaChannel>[],
    this.connectingMeta = false,
  });

  final bool loaded;

  /// Null when the clinic has no connection on this PC yet.
  final MessagesConnection? connection;
  final bool noticesOn;
  final bool busy;

  /// Why the last action did not work (a limit out of range, not available yet...).
  final Failure? failure;

  /// The message key of the last action that worked (saved, test sent, refreshed); [doneCount]
  /// changes with each one, so the screen confirms every one.
  final String? done;
  final int doneCount;

  /// The clinic's Messenger and Instagram connections.
  final List<MetaChannel> meta;
  final bool connectingMeta;

  MessagesSettingsState copyWith({
    bool? loaded,
    MessagesConnection? Function()? connection,
    bool? noticesOn,
    bool? busy,
    Failure? failure,
    bool clearFailure = false,
    String? done,
    int? doneCount,
    List<MetaChannel>? meta,
    bool? connectingMeta,
  }) => MessagesSettingsState(
    loaded: loaded ?? this.loaded,
    connection: connection == null ? this.connection : connection(),
    noticesOn: noticesOn ?? this.noticesOn,
    busy: busy ?? this.busy,
    failure: clearFailure ? null : (failure ?? this.failure),
    done: done ?? this.done,
    doneCount: doneCount ?? this.doneCount,
    meta: meta ?? this.meta,
    connectingMeta: connectingMeta ?? this.connectingMeta,
  );

  @override
  List<Object?> get props => <Object?>[
    loaded,
    connection,
    noticesOn,
    busy,
    failure,
    done,
    doneCount,
    meta,
    connectingMeta,
  ];
}

/// Settings › Messages (specs/016 T019): the connection, the two limits (`settings.clinic`), the
/// member's own notices, and, for the Synapse team only, Send a test and Refresh.
class MessagesSettingsCubit extends Cubit<MessagesSettingsState> {
  MessagesSettingsCubit({
    required this.member,
    required this.watchConnectionUsecase,
    required this.watchNoticesUsecase,
    required this.saveLimitsUsecase,
    required this.setNoticesUsecase,
    required this.sendTestUsecase,
    required this.refreshHealthUsecase,
    this.watchMetaUsecase,
    this.connectMetaUsecase,
  }) : super(const MessagesSettingsState());

  final CurrentMember? member;
  final WatchMessagesConnectionUsecase watchConnectionUsecase;
  final WatchMessageNoticesUsecase watchNoticesUsecase;
  final SaveMessageLimitsUsecase saveLimitsUsecase;
  final SetMessageNoticesUsecase setNoticesUsecase;
  final SendTestMessageUsecase sendTestUsecase;
  final RefreshMessagesHealthUsecase refreshHealthUsecase;
  final WatchMetaChannelsUsecase? watchMetaUsecase;
  final ConnectMetaUsecase? connectMetaUsecase;

  /// Sees **Connect Facebook & Instagram** (owner preset: `settings.clinic`).
  bool get canConnectMeta => connectMetaUsecase != null && canEdit;

  final List<StreamSubscription<dynamic>> _subs = <StreamSubscription<dynamic>>[];

  /// May change the two limits.
  bool get canEdit => member?.can(Permission.settingsClinic) ?? false;

  /// Sees Send a test and Refresh.
  bool get isTeam => member?.isSystem ?? false;

  void _emit(MessagesSettingsState s) {
    if (!isClosed) {
      emit(s);
    }
  }

  void start() {
    _subs.add(
      watchConnectionUsecase(params: const NoParams()).listen(
        (Either<Failure, MessagesConnection?> r) => r.fold(
          (Failure f) => _emit(state.copyWith(loaded: true, failure: f)),
          (MessagesConnection? c) => _emit(state.copyWith(loaded: true, connection: () => c)),
        ),
      ),
    );
    final WatchMetaChannelsUsecase? meta = watchMetaUsecase;
    if (meta != null) {
      _subs.add(
        meta(params: const NoParams()).listen(
          (Either<Failure, List<MetaChannel>> r) =>
              r.fold((Failure _) {}, (List<MetaChannel> m) => _emit(state.copyWith(meta: m))),
        ),
      );
    }
    final String? id = member?.memberId;
    if (id != null) {
      _subs.add(
        watchNoticesUsecase(params: id).listen(
          (Either<Failure, bool> r) =>
              r.fold((Failure _) {}, (bool on) => _emit(state.copyWith(noticesOn: on))),
        ),
      );
    }
  }

  /// Saves both limits as typed ([replyText], [manualText]); a value out of range is refused.
  Future<void> saveLimits({required String replyText, required String manualText}) async {
    final MessagesConnection? c = state.connection;
    if (c == null || state.busy) {
      return;
    }
    _emit(state.copyWith(busy: true, clearFailure: true));
    final Either<Failure, Unit> r = await saveLimitsUsecase(
      params: SaveMessageLimitsParams(
        connectionId: c.id,
        replyLimitMinutes: int.tryParse(replyText.trim()),
        manualDailyLimit: int.tryParse(manualText.trim()),
      ),
    );
    r.fold(
      (Failure f) => _emit(state.copyWith(busy: false, failure: f)),
      (_) => _emit(
        state.copyWith(
          busy: false,
          done: InboxStrings.settingsSaved,
          doneCount: state.doneCount + 1,
        ),
      ),
    );
  }

  Future<void> setNotices(bool on) async {
    final String? id = member?.memberId;
    if (id == null) {
      return;
    }
    _emit(state.copyWith(noticesOn: on));
    final Either<Failure, Unit> r = await setNoticesUsecase(
      params: SetMessageNoticesParams(memberId: id, on: on),
    );
    r.fold((Failure f) => _emit(state.copyWith(noticesOn: !on, failure: f)), (_) {});
  }

  /// Online: subscribes the app to the clinic's Page and records Messenger and Instagram.
  Future<void> connectMeta() async {
    final ConnectMetaUsecase? connect = connectMetaUsecase;
    if (connect == null || state.connectingMeta) {
      return;
    }
    _emit(state.copyWith(connectingMeta: true, clearFailure: true));
    final Either<Failure, Unit> r = await connect(params: const NoParams());
    r.fold(
      (Failure f) => _emit(state.copyWith(connectingMeta: false, failure: f)),
      (_) => _emit(
        state.copyWith(
          connectingMeta: false,
          done: InboxStrings.metaDone,
          doneCount: state.doneCount + 1,
        ),
      ),
    );
  }

  Future<void> sendTest(String to) => _online(
    () => sendTestUsecase(
      params: SendTestMessageParams(connectionId: state.connection!.id, to: to),
    ),
    InboxStrings.settingsTestSent,
  );

  Future<void> refresh() => _online(
    () => refreshHealthUsecase(params: state.connection!.id),
    InboxStrings.settingsRefreshed,
  );

  Future<void> _online(Future<Either<Failure, Unit>> Function() action, String doneKey) async {
    if (state.connection == null || state.busy) {
      return;
    }
    _emit(state.copyWith(busy: true, clearFailure: true));
    final Either<Failure, Unit> r = await action();
    r.fold(
      (Failure f) => _emit(state.copyWith(busy: false, failure: f)),
      (_) => _emit(state.copyWith(busy: false, done: doneKey, doneCount: state.doneCount + 1)),
    );
  }

  @override
  Future<void> close() async {
    for (final StreamSubscription<dynamic> s in _subs) {
      await s.cancel();
    }
    return super.close();
  }
}
