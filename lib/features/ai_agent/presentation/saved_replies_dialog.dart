import 'dart:async';

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/inbox_team_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/ai_agent/data/ai_agent_remote.dart';

/// The clinic's saved replies (`/shortcut` in the Inbox composer): add, edit, delete. Online.
Future<void> showSavedRepliesDialog(BuildContext context, AiAgentRemote remote) =>
    showAppDialog<void>(context, builder: (BuildContext context) => _SavedReplies(remote: remote));

class _SavedReplies extends StatefulWidget {
  const _SavedReplies({required this.remote});

  final AiAgentRemote remote;

  @override
  State<_SavedReplies> createState() => _SavedRepliesState();
}

class _SavedRepliesState extends State<_SavedReplies> {
  List<Map<String, dynamic>>? _rows;
  String? _editing;
  bool _busy = false;
  final TextEditingController _short = TextEditingController();
  final TextEditingController _title = TextEditingController();
  final TextEditingController _body = TextEditingController();

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _short.dispose();
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final List<Map<String, dynamic>> r = await widget.remote.savedReplies();
      if (mounted) setState(() => _rows = r);
    } on Object {
      if (mounted) setState(() => _rows = const <Map<String, dynamic>>[]);
    }
  }

  void _edit(Map<String, dynamic>? r) => setState(() {
    _editing = (r?['id'] as String?) ?? '';
    _short.text = (r?['shortcut'] as String?) ?? '';
    _title.text = (r?['title'] as String?) ?? '';
    _body.text = (r?['body'] as String?) ?? '';
  });

  Future<void> _act(Future<void> Function() f) async {
    setState(() => _busy = true);
    try {
      await f();
      _editing = null;
    } on Object {
      if (mounted) {
        AppToast.show(context, message: InboxTeamStrings.failed.tr(), tone: AppTone.danger);
      }
    }
    await _load();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final List<Map<String, dynamic>>? rows = _rows;
    return AppDialog(
      title: InboxTeamStrings.repliesManage.tr(),
      body: rows == null
          ? const AppSkeleton(rows: 3)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSizes.s8,
              children: <Widget>[
                if (_editing == null) ...<Widget>[
                  if (rows.isEmpty)
                    Text(InboxTeamStrings.repliesNone.tr(), style: context.type.body),
                  for (final Map<String, dynamic> r in rows)
                    Row(
                      spacing: AppSizes.s8,
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            '/${r['shortcut']}  ${r['title']}\n${r['body']}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: context.type.caption.copyWith(color: c.textPrimary),
                          ),
                        ),
                        AppButton(
                          label: InboxTeamStrings.replyEdit.tr(),
                          variant: AppButtonVariant.ghost,
                          onPressed: () => _edit(r),
                        ),
                      ],
                    ),
                ] else ...<Widget>[
                  AppTextField(
                    key: const ValueKey<String>('reply_shortcut'),
                    controller: _short,
                    label: InboxTeamStrings.replyShortcut.tr(),
                    placeholder: 'price',
                  ),
                  AppTextField(
                    key: const ValueKey<String>('reply_title'),
                    controller: _title,
                    label: InboxTeamStrings.replyTitle.tr(),
                  ),
                  AppTextField(
                    key: const ValueKey<String>('reply_body'),
                    controller: _body,
                    label: InboxTeamStrings.replyBody.tr(),
                    help: InboxTeamStrings.replyBodyHelp.tr(),
                    kind: AppTextFieldKind.multiline,
                    minLines: 3,
                    maxLines: 8,
                  ),
                ],
              ],
            ),
      actions: <Widget>[
        if (_editing == null) ...<Widget>[
          AppButton(
            key: const ValueKey<String>('reply_new'),
            label: InboxTeamStrings.replyNew.tr(),
            onPressed: rows == null ? null : () => _edit(null),
          ),
          AppButton(
            label: InboxTeamStrings.close.tr(),
            variant: AppButtonVariant.ghost,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ] else ...<Widget>[
          if (_editing!.isNotEmpty)
            AppButton(
              label: InboxTeamStrings.replyDelete.tr(),
              variant: AppButtonVariant.ghost,
              onPressed: _busy
                  ? null
                  : () => unawaited(_act(() => widget.remote.deleteReply(_editing!))),
            ),
          AppButton(
            label: InboxTeamStrings.cancel.tr(),
            variant: AppButtonVariant.ghost,
            onPressed: () => setState(() => _editing = null),
          ),
          AppButton(
            key: const ValueKey<String>('reply_save'),
            label: InboxTeamStrings.replySave.tr(),
            isLoading: _busy,
            onPressed: _busy
                ? null
                : () {
                    final String sc = _short.text.trim().replaceAll(RegExp(r'^/+'), '');
                    if (sc.isEmpty || _body.text.trim().isEmpty) {
                      return;
                    }
                    unawaited(
                      _act(
                        () => widget.remote.saveReply(
                          _editing!.isEmpty ? null : _editing,
                          sc,
                          _title.text.trim().isEmpty ? sc : _title.text.trim(),
                          _body.text.trim(),
                        ),
                      ),
                    );
                  },
          ),
        ],
      ],
    );
  }
}
