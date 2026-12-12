import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/features/ai_agent/data/ai_agent_remote.dart';

class ChannelsState extends Equatable {
  const ChannelsState({
    this.loading = true,
    this.connections = const <Map<String, dynamic>>[],
    this.errors = const <Map<String, dynamic>>[],
    this.connecting = false,
    this.checking = false,
    this.confirming = false,
    this.session,
    this.error,
  });

  final bool loading;
  final List<Map<String, dynamic>> connections;
  final List<Map<String, dynamic>> errors;

  /// The browser is open on the connect page; the screen waits for its result.
  final bool connecting;
  final bool checking;

  /// The owner pressed Confirm on the accounts the connect page found.
  final bool confirming;

  /// The last connect attempt ({status, error, result}).
  final Map<String, dynamic>? session;

  /// Translation key of the last failure.
  final String? error;

  ChannelsState copyWith({
    bool? loading,
    List<Map<String, dynamic>>? connections,
    List<Map<String, dynamic>>? errors,
    bool? connecting,
    bool? checking,
    bool? confirming,
    Map<String, dynamic>? Function()? session,
    String? Function()? error,
  }) => ChannelsState(
    loading: loading ?? this.loading,
    connections: connections ?? this.connections,
    errors: errors ?? this.errors,
    connecting: connecting ?? this.connecting,
    checking: checking ?? this.checking,
    confirming: confirming ?? this.confirming,
    session: session == null ? this.session : session(),
    error: error == null ? this.error : error(),
  );

  @override
  List<Object?> get props => <Object?>[
    loading,
    connections,
    errors,
    connecting,
    checking,
    confirming,
    session,
    error,
  ];
}

/// Settings › Channels (specs/028 US1): one-click connect through BondX's Meta app, health, errors,
/// check now and disconnect.
class ChannelsCubit extends Cubit<ChannelsState> {
  ChannelsCubit({required this.remote, required this.openUrl, required this.canEdit})
    : super(const ChannelsState());

  final AiAgentRemote remote;

  /// Opens the system browser (desktop) or a new tab (web); injected so tests need no platform.
  final Future<bool> Function(Uri uri) openUrl;
  final bool canEdit;

  Timer? _poll;
  DateTime? _since;

  String _key(Object e) => e is AiAgentFailure ? e.key : 'ai_agent.error.generic';

  Future<void> load() async {
    try {
      final List<Map<String, dynamic>> conns = await remote.connections();
      final List<Map<String, dynamic>> errs = await remote.errors();
      emit(state.copyWith(loading: false, connections: conns, errors: errs));
    } catch (e) {
      emit(state.copyWith(loading: false, error: () => _key(e)));
    }
  }

  Future<void> connect() async {
    if (!canEdit || state.connecting) {
      return;
    }
    emit(state.copyWith(connecting: true, error: () => null, session: () => null));
    try {
      final String url = await remote.connectStart();
      _since = DateTime.now();
      if (!await openUrl(Uri.parse(url))) {
        emit(state.copyWith(connecting: false, error: () => 'ai_agent.error.cannot_open'));
        return;
      }
      _poll?.cancel();
      _poll = Timer.periodic(const Duration(seconds: 4), (_) => _check());
    } catch (e) {
      emit(state.copyWith(connecting: false, error: () => _key(e)));
    }
  }

  Future<void> _check() async {
    if (_since != null && DateTime.now().difference(_since!) > const Duration(minutes: 15)) {
      stopWaiting();
      return;
    }
    try {
      final Map<String, dynamic>? s = await remote.connectStatus();
      if (s == null) {
        return;
      }
      final String status = (s['status'] as String?) ?? 'pending';
      if (status == 'done' || status == 'failed' || status == 'confirm' || status == 'cancelled') {
        _poll?.cancel();
        emit(state.copyWith(connecting: false, session: () => s));
        await load();
      } else {
        emit(state.copyWith(session: () => s));
      }
    } on AiAgentFailure {
      // Offline for a moment: the next tick asks again.
    }
  }

  /// The owner checked the business, number, Page and Instagram names and attaches them to this clinic.
  Future<void> confirm() async {
    final String? id = state.session?['id'] as String?;
    if (!canEdit || id == null || state.confirming) {
      return;
    }
    emit(state.copyWith(confirming: true, error: () => null));
    try {
      await remote.connectConfirm(id);
      emit(
        state.copyWith(
          confirming: false,
          session: () => <String, dynamic>{'id': id, 'status': 'done'},
        ),
      );
      await load();
    } catch (e) {
      emit(state.copyWith(confirming: false, error: () => _key(e)));
      await _check();
    }
  }

  /// Not these accounts: the held tokens are dropped and nothing is attached.
  Future<void> cancelFound() async {
    final String? id = state.session?['id'] as String?;
    if (id == null) {
      return;
    }
    try {
      await remote.connectCancel(id);
    } on AiAgentFailure {
      // Expires by itself in 15 minutes anyway.
    }
    emit(state.copyWith(session: () => null));
  }

  void stopWaiting() {
    _poll?.cancel();
    emit(state.copyWith(connecting: false));
  }

  Future<void> checkNow() async {
    emit(state.copyWith(checking: true, error: () => null));
    try {
      await remote.checkHealth();
      await load();
      emit(state.copyWith(checking: false));
    } catch (e) {
      emit(state.copyWith(checking: false, error: () => _key(e)));
    }
  }

  Future<void> disconnect(String channel, String reason) async {
    try {
      await remote.disconnect(<String>[channel], reason);
      await load();
    } catch (e) {
      emit(state.copyWith(error: () => _key(e)));
    }
  }

  Future<void> dismiss(String id) async {
    try {
      await remote.dismissError(id);
      await load();
    } catch (e) {
      emit(state.copyWith(error: () => _key(e)));
    }
  }

  @override
  Future<void> close() {
    _poll?.cancel();
    return super.close();
  }
}
