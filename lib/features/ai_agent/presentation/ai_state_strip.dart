import 'dart:async';

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/ai_agent_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/features/ai_agent/data/ai_agent_remote.dart';

/// The AI agent's state in the open conversation (specs/028 US2 acceptance 9): **AI replying**,
/// **AI paused until 14:05** or **Waiting for you**, with **Take over** and **Give back to AI**. Read online
/// every 30 seconds; hidden when the clinic's agent is off or the PC is offline.
class AiStateStrip extends StatefulWidget {
  const AiStateStrip({
    required this.conversationId,
    required this.remote,
    required this.canReply,
    super.key,
  });

  final String conversationId;
  final AiAgentRemote remote;
  final bool canReply;

  @override
  State<AiStateStrip> createState() => _AiStateStripState();
}

class _AiStateStripState extends State<AiStateStrip> {
  Map<String, dynamic>? _s;
  Timer? _timer;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => unawaited(_load()));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final Map<String, dynamic>? s = await widget.remote.aiState(widget.conversationId);
      if (mounted) setState(() => _s = s);
    } on Object {
      if (mounted) setState(() => _s = null);
    }
  }

  Future<void> _set(String action) async {
    setState(() => _busy = true);
    try {
      await widget.remote.aiSet(widget.conversationId, action);
    } on Object {
      // The strip reads the state again below; a refusal leaves it as it was.
    }
    await _load();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final Map<String, dynamic>? s = _s;
    if (s == null) {
      return const SizedBox.shrink();
    }
    final AppColors c = context.colors;
    final String state = (s['ai_state'] as String?) ?? 'auto';
    final DateTime? until = DateTime.tryParse((s['ai_paused_until'] as String?) ?? '')?.toLocal();
    final String label = switch (state) {
      'paused' when until != null => AiAgentStrings.stripPausedUntil.tr(
        args: <String>[AppFormat.time24(until)],
      ),
      'paused' => AiAgentStrings.stripTakenOver.tr(),
      'handover' => AiAgentStrings.stripWaiting.tr(),
      _ => AiAgentStrings.stripReplying.tr(),
    };
    final String? reason = state == 'handover' ? s['ai_handover_reason'] as String? : null;
    return Container(
      key: const ValueKey<String>('ai_state_strip'),
      color: state == 'handover' ? c.warningSoft : c.surfaceSunken,
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSizes.s12,
        vertical: AppSizes.s4,
      ),
      child: Row(
        spacing: AppSizes.s8,
        children: <Widget>[
          Icon(state == 'auto' ? AppIcons.chat : AppIcons.user, size: 16, color: c.textSecondary),
          Expanded(
            child: Text(
              reason == null ? label : '$label · ${'ai_agent.handover_reason.$reason'.tr()}',
              style: context.type.caption,
            ),
          ),
          if (widget.canReply)
            AppButton(
              key: const ValueKey<String>('ai_state_action'),
              label: (state == 'auto' ? AiAgentStrings.takeOver : AiAgentStrings.giveBack).tr(),
              variant: AppButtonVariant.ghost,
              isLoading: _busy,
              onPressed: _busy ? null : () => _set(state == 'auto' ? 'take_over' : 'give_back'),
            ),
        ],
      ),
    );
  }
}
