import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/region/web_replies.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/desk_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/utils/time_input.dart';
import 'package:synapse/core/utils/whatsapp_link.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/desk/data/web_reply_source.dart';
import 'package:url_launcher/url_launcher.dart';

/// Who the reply goes to and what it is about (specs/031 C). The message goes to the number's primary owner
/// ([recipient]); when the visit is for someone else on that number, it names the patient ([patient]).
class WebReplyRequest {
  const WebReplyRequest({
    required this.kind,
    required this.contactId,
    required this.phone,
    required this.recipient,
    required this.patient,
    this.appointmentId,
    this.heldDate,
    this.heldTime,
    this.doctorName,
    this.reason,
  });

  final WebReplyKind kind;
  final String contactId;
  final String phone;
  final String recipient;
  final String patient;
  final String? appointmentId;
  final String? heldDate;
  final String? heldTime;
  final String? doctorName;

  /// Why the request was declined (what reception typed).
  final String? reason;
}

/// The message with its words filled for [lang]: the first name of the recipient, the visit's day, time, doctor,
/// branch and map link, the booking page and the reason.
String webReplyText({
  required WebReplies replies,
  required WebReplyRequest r,
  required WebReplyFacts f,
  required String lang,
}) {
  final String? date = f.date ?? r.heldDate;
  final DateTime? day = DateTime.tryParse(date ?? '');
  final String? time = f.time ?? r.heldTime;
  final int? min = _minutes(time);
  final String? address = (f.branchAddress ?? '').trim().isEmpty ? null : f.branchAddress!.trim();
  final String? map =
      replies.mapLink ??
      (address == null
          ? null
          : Uri.https('maps.google.com', '/', <String, String>{'q': address}).toString());
  return WebReplies.render(replies.template(r.kind, lang), <String, String?>{
    'name': r.recipient.trim().split(RegExp(r'\s+')).first,
    'patient': r.patient,
    'day': day == null ? null : AppFormat.weekdayDate(day, lang),
    'time': min == null
        ? null
        : TimeInput.clock(
            min,
            amLabel: lang == 'en' ? 'AM' : 'ص',
            pmLabel: lang == 'en' ? 'PM' : 'م',
          ),
    'doctor': f.doctor ?? r.doctorName,
    'branch': <String>[?f.branch, ?address].join(' - '),
    'map': map,
    'booking': replies.bookingLink,
    'reason': r.reason,
    'clinic': f.clinic,
  });
}

int? _minutes(String? hhmm) {
  final RegExpMatch? m = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(hhmm ?? '');
  return m == null ? null : int.parse(m.group(1)!) * 60 + int.parse(m.group(2)!);
}

/// After Confirm / Decline of a website request: the ready message with [Send on WhatsApp] and [Skip]. Opens
/// WhatsApp Web with the text, or the person's inbox conversation with the text copied when the inbox has one.
/// A number that refused WhatsApp gets "call instead". "Don't ask again on this PC" is remembered. Nothing is ever
/// sent by itself; opening the message to send is logged on the person's timeline.
Future<void> offerWebReply(
  BuildContext context, {
  required WebReplyRequest request,
  required WebReplies replies,
  required WebReplySource source,
  required Future<String?> Function(String key) readSetting,
  required Future<void> Function(String key, String value) writeSetting,
}) async {
  if (request.phone.replaceAll(RegExp(r'\D'), '').isEmpty) {
    return;
  }
  if (await readSetting(WebReplySource.offerKey) == 'never') {
    return;
  }
  final WebReplyFacts facts = await source.facts(
    contactId: request.contactId,
    phone: request.phone,
    appointmentId: request.appointmentId,
  );
  if (!context.mounted) {
    return;
  }
  await showAppDialog<void>(
    context,
    builder: (BuildContext c) => _WebReplyDialog(
      request: request,
      replies: replies,
      facts: facts,
      lang: context.locale.languageCode == 'en' ? 'en' : 'ar',
      onSend: (String text) async {
        final String? conv = facts.conversationId;
        if (conv != null) {
          await Clipboard.setData(ClipboardData(text: text));
          if (context.mounted) {
            AppToast.show(context, message: DeskStrings.webReplyCopied.tr());
            context.go(AppRoutes.inboxOf(conv));
          }
        } else {
          final Uri? uri = WhatsappLink.web(request.phone, text: text);
          if (uri != null) {
            unawaited(
              launchUrl(uri, mode: LaunchMode.externalApplication).catchError((Object _) => false),
            );
          }
        }
        await source.logSent(
          request.contactId,
          kind: request.kind.name,
          to: request.phone,
          via: conv != null ? 'inbox' : 'whatsapp_web',
        );
      },
      onNever: () => writeSetting(WebReplySource.offerKey, 'never'),
    ),
  );
}

class _WebReplyDialog extends StatefulWidget {
  const _WebReplyDialog({
    required this.request,
    required this.replies,
    required this.facts,
    required this.lang,
    required this.onSend,
    required this.onNever,
  });

  final WebReplyRequest request;
  final WebReplies replies;
  final WebReplyFacts facts;
  final String lang;
  final Future<void> Function(String text) onSend;
  final Future<void> Function() onNever;

  @override
  State<_WebReplyDialog> createState() => _WebReplyDialogState();
}

class _WebReplyDialogState extends State<_WebReplyDialog> {
  late String _lang = widget.lang;
  late final TextEditingController _text = TextEditingController(text: _build());
  bool _never = false;

  String _build() =>
      webReplyText(replies: widget.replies, r: widget.request, f: widget.facts, lang: _lang);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _close({String? send}) async {
    final NavigatorState nav = Navigator.of(context);
    if (_never) {
      await widget.onNever();
    }
    if (send != null) {
      await widget.onSend(send);
    }
    nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final WebReplyRequest r = widget.request;
    final bool forOther = r.patient.trim() != r.recipient.trim();
    final AppColors c = context.colors;
    final bool confirmed = r.kind == WebReplyKind.confirmed;
    return AppDialog(
      title: confirmed
          ? DeskStrings.webReplyTitleConfirm.tr()
          : DeskStrings.webReplyTitleDecline.tr(),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s12,
        children: <Widget>[
          Text(
            forOther
                ? DeskStrings.webReplyToFor.tr(args: <String>[r.recipient, r.phone, r.patient])
                : DeskStrings.webReplyTo.tr(args: <String>[r.recipient, r.phone]),
            style: context.type.body,
          ),
          if (widget.facts.refused) ...<Widget>[
            Text(
              DeskStrings.webReplyRefused.tr(),
              key: const ValueKey<String>('web_reply_refused'),
              style: context.type.body.copyWith(color: c.warning),
            ),
          ] else ...<Widget>[
            AppSegmented<String>(
              key: const ValueKey<String>('web_reply_lang'),
              segments: <AppSegment<String>>[
                AppSegment<String>(value: 'ar', label: DeskStrings.webReplyArabic.tr()),
                AppSegment<String>(value: 'en', label: DeskStrings.webReplyEnglish.tr()),
              ],
              value: _lang,
              onChanged: (String l) => setState(() {
                _lang = l;
                _text.text = _build();
              }),
            ),
            AppTextField(
              key: const ValueKey<String>('web_reply_text'),
              controller: _text,
              label: DeskStrings.webReplyMessage.tr(),
              help: DeskStrings.webReplyMessageHelp.tr(),
              description: widget.facts.conversationId != null
                  ? DeskStrings.webReplyViaInbox.tr()
                  : DeskStrings.webReplyViaWeb.tr(),
              minLines: 5,
              maxLines: 10,
              onChanged: (_) => setState(() {}),
            ),
          ],
          AppCheckbox(
            key: const ValueKey<String>('web_reply_never'),
            value: _never,
            label: DeskStrings.webReplyNever.tr(),
            description: DeskStrings.webReplyNeverHint.tr(),
            onChanged: (bool v) => setState(() => _never = v),
          ),
        ],
      ),
      actions: <Widget>[
        AppButton(
          key: const ValueKey<String>('web_reply_skip'),
          label: DeskStrings.webReplySkip.tr(),
          variant: AppButtonVariant.secondary,
          onPressed: () => unawaited(_close()),
        ),
        if (widget.facts.refused)
          AppButton(
            key: const ValueKey<String>('web_reply_copy_number'),
            label: DeskStrings.webReplyCopyNumber.tr(),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: r.phone));
              await _close();
            },
          )
        else
          AppButton(
            key: const ValueKey<String>('web_reply_send'),
            label: DeskStrings.webReplySend.tr(),
            disabledReason: DeskStrings.webReplyEmpty.tr(),
            onPressed: _text.text.trim().isEmpty
                ? null
                : () => unawaited(_close(send: _text.text.trim())),
          ),
      ],
    );
  }
}
