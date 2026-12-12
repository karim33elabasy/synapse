import 'dart:async';

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:synapse/core/strings/inbox_team_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/ai_agent/data/ai_agent_remote.dart';

/// The team's tools in the open conversation (specs/028 round 2, unified inbox): who handles it (assign), the
/// internal notes patients never see, the people reached through this number (specs/031 6: the chat opens on the
/// number's owner and staff picks who it is about), and a phone typed in the chat that waits for reception to
/// confirm who wrote (specs/028 H1: never linked by itself). Read online in one call; hidden offline.
class InboxTeamPanel extends StatefulWidget {
  const InboxTeamPanel({
    required this.conversationId,
    required this.remote,
    required this.canReply,
    this.onOpenPerson,
    super.key,
  });

  final String conversationId;
  final AiAgentRemote remote;
  final bool canReply;

  /// Opens a person's profile (the 360 card) from the "people on this number" list; null hides the link.
  final ValueChanged<String>? onOpenPerson;

  @override
  State<InboxTeamPanel> createState() => _InboxTeamPanelState();
}

class _InboxTeamPanelState extends State<InboxTeamPanel> {
  Map<String, dynamic>? _t;
  bool _notesOpen = false;
  bool _busy = false;
  final TextEditingController _note = TextEditingController();

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final Map<String, dynamic> t = await widget.remote.team(widget.conversationId);
      if (mounted) setState(() => _t = t);
    } on Object {
      if (mounted) setState(() => _t = null);
    }
  }

  Future<void> _run(Future<void> Function() f) async {
    setState(() => _busy = true);
    try {
      await f();
    } on Object {
      if (mounted) {
        AppToast.show(context, message: InboxTeamStrings.failed.tr(), tone: AppTone.danger);
      }
    }
    await _load();
    if (mounted) setState(() => _busy = false);
  }

  List<Map<String, dynamic>> _list(String key) =>
      ((_t?[key] as List<dynamic>?) ?? const <dynamic>[]).cast<Map<String, dynamic>>();

  @override
  Widget build(BuildContext context) {
    final Map<String, dynamic>? t = _t;
    if (t == null) {
      return const SizedBox.shrink();
    }
    final AppColors c = context.colors;
    final List<Map<String, dynamic>> members = _list('members');
    final List<Map<String, dynamic>> notes = _list('notes');
    final List<Map<String, dynamic>> people = _list('people');
    final Map<String, dynamic>? claim = t['claim'] as Map<String, dynamic>?;
    final String? assignee = t['assignee'] as String?;
    final String? me = t['me'] as String?;
    Map<String, dynamic>? who;
    for (final Map<String, dynamic> m in members) {
      if (m['id'] == assignee) who = m;
    }
    return Container(
      key: const ValueKey<String>('inbox_team_panel'),
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSizes.s12,
        vertical: AppSizes.s8,
      ),
      decoration: BoxDecoration(
        color: c.surfaceSunken,
        border: Border(top: BorderSide(color: c.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          if (claim != null) _claim(context, claim),
          Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              SizedBox(
                width: AppSizes.formMax / 2,
                child: AppSelect<Map<String, dynamic>>(
                  key: const ValueKey<String>('inbox_assign'),
                  items: <Map<String, dynamic>>[
                    <String, dynamic>{'id': null, 'name': InboxTeamStrings.nobody.tr()},
                    ...members,
                  ],
                  labelOf: (Map<String, dynamic> m) => (m['name'] as String?) ?? '',
                  value: who,
                  placeholder: InboxTeamStrings.assignTo.tr(),
                  onChanged: (Map<String, dynamic> m) => widget.canReply
                      ? unawaited(
                          _run(
                            () => widget.remote.assign(widget.conversationId, m['id'] as String?),
                          ),
                        )
                      : null,
                ),
              ),
              if (widget.canReply && me != null && assignee != me)
                AppButton(
                  key: const ValueKey<String>('inbox_assign_me'),
                  label: InboxTeamStrings.assignMe.tr(),
                  variant: AppButtonVariant.ghost,
                  onPressed: _busy
                      ? null
                      : () =>
                            unawaited(_run(() => widget.remote.assign(widget.conversationId, me))),
                ),
              AppButton(
                key: const ValueKey<String>('inbox_notes_toggle'),
                label: InboxTeamStrings.notesCount.tr(args: <String>['${notes.length}']),
                icon: AppIcons.edit,
                variant: AppButtonVariant.ghost,
                onPressed: () => setState(() => _notesOpen = !_notesOpen),
              ),
              if (people.length > 1)
                AppChip(
                  label: InboxTeamStrings.peopleOnNumber.tr(args: <String>['${people.length}']),
                  icon: AppIcons.user,
                ),
            ],
          ),
          if (people.length > 1)
            Wrap(
              spacing: AppSizes.s8,
              runSpacing: AppSizes.s4,
              children: <Widget>[
                for (final Map<String, dynamic> p in people)
                  AppButton(
                    label: _personLabel(p),
                    variant: AppButtonVariant.ghost,
                    onPressed: widget.onOpenPerson == null
                        ? null
                        : () => widget.onOpenPerson!(p['person_id'] as String),
                  ),
              ],
            ),
          if (_notesOpen) _notes(context, notes),
        ],
      ),
    );
  }

  String _personLabel(Map<String, dynamic> p) {
    final String name = (p['name'] as String?) ?? '';
    if (p['is_owner'] == true) {
      return '$name · ${InboxTeamStrings.owner.tr()}';
    }
    final String? rel = p['relation'] as String?;
    return rel == null ? name : '$name · ${'inbox_team.relation.$rel'.tr()}';
  }

  Widget _claim(BuildContext context, Map<String, dynamic> claim) {
    final AppColors c = context.colors;
    final List<Map<String, dynamic>> people =
        ((claim['people'] as List<dynamic>?) ?? const <dynamic>[]).cast<Map<String, dynamic>>();
    final String said = <String>[
      if (claim['name'] is String) claim['name'] as String,
      (claim['phone'] as String?) ?? '',
    ].join(' · ');
    return AppBanner(
      key: const ValueKey<String>('inbox_claim'),
      message: people.isEmpty
          ? InboxTeamStrings.claimNobody.tr(args: <String>[said])
          : InboxTeamStrings.claimSome.tr(args: <String>[said]),
      icon: AppIcons.warning,
      fg: c.warning,
      bg: c.warningSoft,
      action: !widget.canReply || people.isEmpty
          ? null
          : Wrap(
              spacing: AppSizes.s8,
              children: <Widget>[
                for (final Map<String, dynamic> p in people.take(3))
                  AppButton(
                    label: InboxTeamStrings.claimIs.tr(
                      args: <String>[(p['name'] as String?) ?? ''],
                    ),
                    variant: AppButtonVariant.secondary,
                    onPressed: _busy
                        ? null
                        : () => unawaited(() async {
                            final bool ok = await showAppConfirm(
                              context,
                              title: InboxTeamStrings.claimConfirmTitle.tr(),
                              body: InboxTeamStrings.claimConfirmBody.tr(
                                args: <String>[(p['name'] as String?) ?? ''],
                              ),
                              confirmLabel: InboxTeamStrings.claimConfirmOk.tr(),
                              cancelLabel: InboxTeamStrings.cancel.tr(),
                            );
                            if (ok) {
                              await _run(
                                () => widget.remote.confirmClaim(
                                  widget.conversationId,
                                  p['person_id'] as String,
                                ),
                              );
                            }
                          }()),
                  ),
              ],
            ),
    );
  }

  Widget _notes(BuildContext context, List<Map<String, dynamic>> notes) {
    final AppColors c = context.colors;
    Future<void> add() async {
      final String body = _note.text.trim();
      if (body.isEmpty) {
        return;
      }
      _note.clear();
      await _run(() => widget.remote.addNote(widget.conversationId, body));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        Text(
          InboxTeamStrings.notesHelp.tr(),
          style: context.type.caption.copyWith(color: c.textMuted),
        ),
        for (final Map<String, dynamic> n in notes)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSizes.s8,
            children: <Widget>[
              Icon(AppIcons.edit, size: AppSizes.s16, color: c.textMuted),
              Expanded(
                child: Text(
                  '${n['body']}\n${n['by'] ?? ''} · ${AppFormat.dateTimeNumeric(DateTime.parse(n['at'] as String))}',
                  style: context.type.caption,
                ),
              ),
              if (n['mine'] == true)
                AppButton(
                  label: InboxTeamStrings.noteDelete.tr(),
                  variant: AppButtonVariant.ghost,
                  onPressed: _busy
                      ? null
                      : () => unawaited(_run(() => widget.remote.deleteNote(n['id'] as String))),
                ),
            ],
          ),
        if (widget.canReply)
          CallbackShortcuts(
            bindings: <ShortcutActivator, VoidCallback>{
              const SingleActivator(LogicalKeyboardKey.enter, control: true): () =>
                  unawaited(add()),
            },
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: AppSizes.s8,
              children: <Widget>[
                Expanded(
                  child: AppTextField(
                    key: const ValueKey<String>('inbox_note_field'),
                    controller: _note,
                    kind: AppTextFieldKind.multiline,
                    minLines: 1,
                    maxLines: 4,
                    placeholder: InboxTeamStrings.notePlaceholder.tr(),
                  ),
                ),
                AppButton(
                  key: const ValueKey<String>('inbox_note_add'),
                  label: InboxTeamStrings.noteAdd.tr(),
                  variant: AppButtonVariant.secondary,
                  onPressed: _busy ? null : () => unawaited(add()),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
