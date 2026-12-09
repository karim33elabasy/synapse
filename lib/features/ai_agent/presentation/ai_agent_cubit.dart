import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/features/ai_agent/data/ai_agent_remote.dart';
import 'package:synapse/features/ai_agent/domain/agent_settings.dart';

/// One line of the test chat.
class TestTurn extends Equatable {
  const TestTurn({required this.fromCustomer, required this.text, this.note});

  final bool fromCustomer;
  final String text;

  /// What the agent did on that turn (a tool, a hand-over), shown small under its answer.
  final String? note;

  @override
  List<Object?> get props => <Object?>[fromCustomer, text, note];
}

class AiAgentState extends Equatable {
  const AiAgentState({
    this.loading = true,
    this.settings = AgentSettings.empty,
    this.knowledge = const <Map<String, dynamic>>[],
    this.usage = const <String, dynamic>{},
    this.chat = const <TestTurn>[],
    this.busy = false,
    this.thinking = false,
    this.error,
    this.saved = 0,
  });

  final bool loading;
  final AgentSettings settings;
  final List<Map<String, dynamic>> knowledge;
  final Map<String, dynamic> usage;
  final List<TestTurn> chat;
  final bool busy;
  final bool thinking;

  /// Translation key of the last failure, shown once in a banner.
  final String? error;

  /// Changes after each successful save, so the screen confirms it.
  final int saved;

  AiAgentState copyWith({
    bool? loading,
    AgentSettings? settings,
    List<Map<String, dynamic>>? knowledge,
    Map<String, dynamic>? usage,
    List<TestTurn>? chat,
    bool? busy,
    bool? thinking,
    String? Function()? error,
    int? saved,
  }) => AiAgentState(
    loading: loading ?? this.loading,
    settings: settings ?? this.settings,
    knowledge: knowledge ?? this.knowledge,
    usage: usage ?? this.usage,
    chat: chat ?? this.chat,
    busy: busy ?? this.busy,
    thinking: thinking ?? this.thinking,
    error: error == null ? this.error : error(),
    saved: saved ?? this.saved,
  );

  @override
  List<Object?> get props => <Object?>[
    loading,
    settings,
    knowledge,
    usage,
    chat,
    busy,
    thinking,
    error,
    saved,
  ];
}

/// Settings › AI agent: the settings rows, the knowledge base, the test chat and the usage.
class AiAgentCubit extends Cubit<AiAgentState> {
  AiAgentCubit({required this.remote, required this.canEdit}) : super(const AiAgentState());

  final AiAgentRemote remote;
  final bool canEdit;

  String _key(Object e) => e is AiAgentFailure ? e.key : 'ai_agent.error.generic';

  Future<void> load() async {
    emit(state.copyWith(loading: true, error: () => null));
    try {
      final Map<String, dynamic>? s = await remote.settings();
      final List<Map<String, dynamic>> kb = await remote.knowledge();
      Map<String, dynamic> usage = const <String, dynamic>{};
      try {
        usage = await remote.usage();
      } on AiAgentFailure {
        usage = const <String, dynamic>{};
      }
      emit(
        state.copyWith(
          loading: false,
          settings: s == null ? AgentSettings.empty : AgentSettings(s),
          knowledge: kb,
          usage: usage,
        ),
      );
    } catch (e) {
      emit(state.copyWith(loading: false, error: () => _key(e)));
    }
  }

  /// Saves the changed keys; the screen shows the new value at once and goes back on failure.
  Future<bool> save(Map<String, Object?> patch) async {
    if (!canEdit) {
      return false;
    }
    final AgentSettings before = state.settings;
    emit(state.copyWith(settings: before.merge(patch), busy: true, error: () => null));
    try {
      await remote.saveSettings(patch);
      emit(state.copyWith(busy: false, saved: state.saved + 1));
      return true;
    } catch (e) {
      emit(state.copyWith(settings: before, busy: false, error: () => _key(e)));
      return false;
    }
  }

  Future<void> refreshKnowledge() async {
    try {
      emit(state.copyWith(knowledge: await remote.knowledge()));
    } catch (e) {
      emit(state.copyWith(error: () => _key(e)));
    }
  }

  Future<bool> saveNote({
    String? id,
    required String kind,
    required String title,
    required String body,
  }) async {
    emit(state.copyWith(busy: true, error: () => null));
    try {
      await remote.saveNote(id: id, kind: kind, title: title, body: body);
      emit(state.copyWith(busy: false, saved: state.saved + 1));
      await refreshKnowledge();
      return true;
    } catch (e) {
      emit(state.copyWith(busy: false, error: () => _key(e)));
      return false;
    }
  }

  Future<void> upload(String name, Uint8List bytes) async {
    emit(state.copyWith(busy: true, error: () => null));
    try {
      await remote.uploadFile(name: name, bytes: bytes);
      emit(state.copyWith(busy: false, saved: state.saved + 1));
      await refreshKnowledge();
    } catch (e) {
      emit(state.copyWith(busy: false, error: () => _key(e)));
    }
  }

  Future<void> deleteKnowledge(String id) async {
    try {
      await remote.deleteKnowledge(id);
      await refreshKnowledge();
    } catch (e) {
      emit(state.copyWith(error: () => _key(e)));
    }
  }

  Future<void> ask(String text) async {
    final String t = text.trim();
    if (t.isEmpty || state.thinking) {
      return;
    }
    final List<TestTurn> chat = <TestTurn>[...state.chat, TestTurn(fromCustomer: true, text: t)];
    emit(state.copyWith(chat: chat, thinking: true, error: () => null));
    try {
      final Map<String, dynamic> r = await remote.test(<Map<String, String>>[
        for (final TestTurn x in chat)
          <String, String>{'role': x.fromCustomer ? 'user' : 'model', 'text': x.text},
      ]);
      final List<dynamic> tools = (r['tools'] as List<dynamic>?) ?? const <dynamic>[];
      final String? handover = r['handover'] as String?;
      final List<String> notes = <String>[
        for (final dynamic x in tools)
          if (x is Map && x['name'] is String)
            '${x['name']}${x['kind'] != null ? ' (${x['kind']})' : ''}',
        if (handover != null) 'handover: $handover',
      ];
      emit(
        state.copyWith(
          thinking: false,
          chat: <TestTurn>[
            ...chat,
            TestTurn(
              fromCustomer: false,
              text: (r['reply'] as String?) ?? '',
              note: notes.isEmpty ? null : notes.join(' · '),
            ),
          ],
        ),
      );
    } catch (e) {
      emit(state.copyWith(thinking: false, error: () => _key(e)));
    }
  }

  void clearChat() => emit(state.copyWith(chat: const <TestTurn>[]));

  void dismissError() => emit(state.copyWith(error: () => null));
}
