import 'dart:async';

import 'package:dartz/dartz.dart' show Either, Unit;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/inbox/domain/entities/conversation_entity.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_person.dart';

/// The questions pinned above the reply box that cannot be closed: "Is this their number?" and,
/// for a shared number, "Who is writing?". Answering needs the internet; the answer comes back
/// through sync and the question leaves by itself.
class BlockingQuestions extends StatefulWidget {
  const BlockingQuestions({
    required this.conversation,
    required this.answerPhone,
    required this.attach,
    required this.people,
    super.key,
  });

  final ConversationEntity conversation;
  final Future<Either<Failure, Unit>> Function({required bool yes}) answerPhone;
  final Future<Either<Failure, Unit>> Function(String? contactId) attach;

  /// Everyone on the number, for "Who is writing?".
  final Future<List<SharedPerson>> Function() people;

  /// True when a question stops the reply box until it is answered.
  static bool blocks(ConversationEntity c) => c.needsPerson;

  @override
  State<BlockingQuestions> createState() => _BlockingQuestionsState();
}

class _BlockingQuestionsState extends State<BlockingQuestions> {
  late Future<List<SharedPerson>> _people = widget.people();
  bool _busy = false;

  @override
  void didUpdateWidget(BlockingQuestions old) {
    super.didUpdateWidget(old);
    if (old.conversation.id != widget.conversation.id) {
      _people = widget.people();
    }
  }

  Future<void> _run(Future<Either<Failure, Unit>> Function() action) async {
    setState(() => _busy = true);
    final Either<Failure, Unit> r = await action();
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    r.fold((Failure f) {
      AppToast.show(
        context,
        message: f is NeedsInternetFailure
            ? InboxStrings.personLinkOffline.tr()
            : f.messageKey.tr(),
        tone: f is NeedsInternetFailure ? AppTone.info : AppTone.danger,
      );
    }, (_) {});
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final ConversationEntity cv = widget.conversation;
    final String? phone = cv.pendingPhone;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSizes.s12, AppSizes.s8, AppSizes.s12, 0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSizes.s8,
        children: <Widget>[
          if (cv.needsPerson)
            FutureBuilder<List<SharedPerson>>(
              future: _people,
              builder: (BuildContext context, AsyncSnapshot<List<SharedPerson>> snap) => _Question(
                key: const ValueKey<String>('inbox_who'),
                banner: AppBanner(
                  message: InboxStrings.questionWho.tr(),
                  icon: AppIcons.warning,
                  fg: c.warning,
                  bg: c.warningSoft,
                ),
                actions: <Widget>[
                  for (final SharedPerson p in snap.data ?? const <SharedPerson>[])
                    AppButton(
                      label: p.name,
                      variant: AppButtonVariant.secondary,
                      onPressed: _busy ? null : () => unawaited(_run(() => widget.attach(p.id))),
                    ),
                  AppButton(
                    label: InboxStrings.questionSomeoneNew.tr(),
                    variant: AppButtonVariant.ghost,
                    onPressed: _busy ? null : () => unawaited(_run(() => widget.attach(null))),
                  ),
                ],
              ),
            ),
          if (phone != null)
            _Question(
              key: const ValueKey<String>('inbox_number'),
              banner: AppBanner(
                message: InboxStrings.questionNumber.tr(args: <String>[phone]),
                icon: AppIcons.phone,
                fg: c.info,
                bg: c.infoSoft,
              ),
              actions: <Widget>[
                AppButton(
                  label: InboxStrings.questionYesAdd.tr(),
                  variant: AppButtonVariant.secondary,
                  onPressed: _busy
                      ? null
                      : () => unawaited(_run(() => widget.answerPhone(yes: true))),
                ),
                AppButton(
                  label: InboxStrings.boardNo.tr(),
                  variant: AppButtonVariant.ghost,
                  onPressed: _busy
                      ? null
                      : () => unawaited(_run(() => widget.answerPhone(yes: false))),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// A question: the banner, then its answers.
class _Question extends StatelessWidget {
  const _Question({required this.banner, required this.actions, super.key});

  final Widget banner;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: AppSizes.s8,
      children: <Widget>[
        banner,
        Wrap(spacing: AppSizes.s8, runSpacing: AppSizes.s8, children: actions),
      ],
    );
  }
}
