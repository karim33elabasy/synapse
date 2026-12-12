import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/region/web_replies.dart';
import 'package:synapse/core/strings/settings_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/settings/presentation/manager/clinic_rules_cubit.dart';

/// Settings > Clinic rules > Replies to website requests (`settings.web_replies`, specs/031 C): the WhatsApp
/// messages reception is offered after Confirm / Decline on the Desk, in Arabic and English, and the booking page and
/// map links they carry. Nothing is sent by itself. The "offer on this PC" switch is this PC's own.
class WebRepliesSection extends StatefulWidget {
  const WebRepliesSection({
    required this.initial,
    required this.busy,
    this.readSetting,
    this.writeSetting,
    super.key,
  });

  final WebReplies initial;
  final bool busy;
  final Future<String?> Function(String key)? readSetting;
  final Future<void> Function(String key, String value)? writeSetting;

  /// The device setting shared with the Desk (`WebReplySource.offerKey`).
  static const String offerKey = 'web_reply_offer';

  @override
  State<WebRepliesSection> createState() => _WebRepliesSectionState();
}

class _WebRepliesSectionState extends State<WebRepliesSection> {
  late final Map<String, TextEditingController> _c = <String, TextEditingController>{
    'confirm_ar': TextEditingController(
      text: widget.initial.template(WebReplyKind.confirmed, 'ar'),
    ),
    'confirm_en': TextEditingController(
      text: widget.initial.template(WebReplyKind.confirmed, 'en'),
    ),
    'decline_ar': TextEditingController(text: widget.initial.template(WebReplyKind.declined, 'ar')),
    'decline_en': TextEditingController(text: widget.initial.template(WebReplyKind.declined, 'en')),
    'booking': TextEditingController(text: widget.initial.bookingLink ?? ''),
    'map': TextEditingController(text: widget.initial.mapLink ?? ''),
  };
  String? _linkError;
  bool? _offer;

  @override
  void initState() {
    super.initState();
    unawaited(_loadOffer());
  }

  Future<void> _loadOffer() async {
    final String? v = await widget.readSetting?.call(WebRepliesSection.offerKey);
    if (mounted) {
      setState(() => _offer = v != 'never');
    }
  }

  @override
  void dispose() {
    for (final TextEditingController c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _t(String k) => _c[k]!.text.trim();

  WebReplies get _value => WebReplies(
    confirm: <String, String>{'ar': _t('confirm_ar'), 'en': _t('confirm_en')},
    decline: <String, String>{'ar': _t('decline_ar'), 'en': _t('decline_en')},
    bookingLink: _t('booking').isEmpty ? null : _t('booking'),
    mapLink: _t('map').isEmpty ? null : _t('map'),
  );

  void _save() {
    for (final String k in <String>['booking', 'map']) {
      if (_t(k).isNotEmpty && !WebReplies.linkPattern.hasMatch(_t(k))) {
        setState(() => _linkError = SettingsStrings.webRepliesLinkBad.tr());
        return;
      }
    }
    setState(() => _linkError = null);
    unawaited(
      context.read<ClinicRulesCubit>().save(<String, dynamic>{'web_replies': _value.toJson()}),
    );
  }

  @override
  Widget build(BuildContext context) {
    final WebReplies v = _value;
    final WebReplies i = widget.initial;
    final bool changed =
        v.bookingLink != i.bookingLink ||
        v.mapLink != i.mapLink ||
        <WebReplyKind>[WebReplyKind.confirmed, WebReplyKind.declined].any(
          (WebReplyKind k) =>
              <String>['ar', 'en'].any((String l) => v.template(k, l) != i.template(k, l)),
        );
    Widget field(String k, String label, {bool long = true}) => AppTextField(
      key: ValueKey<String>('web_replies_$k'),
      controller: _c[k],
      label: label,
      minLines: long ? 4 : 1,
      maxLines: long ? 8 : 1,
      maxLength: long ? 700 : 300,
      errorText: long ? null : _linkError,
      onChanged: (_) => setState(() => _linkError = null),
    );
    return AppSection(
      title: SettingsStrings.webRepliesTitle.tr(),
      icon: AppIcons.chat,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          Text(SettingsStrings.webRepliesIntro.tr(), style: context.type.caption),
          Text(
            SettingsStrings.webRepliesWords.tr(
              args: <String>[WebReplies.placeholders.map((String p) => '{$p}').join('  ')],
            ),
            style: context.type.caption,
          ),
          if (_offer != null && widget.writeSetting != null)
            AppCheckbox(
              key: const ValueKey<String>('web_replies_offer'),
              value: _offer!,
              label: SettingsStrings.webRepliesOffer.tr(),
              description: SettingsStrings.webRepliesOfferHint.tr(),
              onChanged: (bool on) {
                setState(() => _offer = on);
                unawaited(widget.writeSetting!(WebRepliesSection.offerKey, on ? 'ask' : 'never'));
              },
            ),
          field('confirm_ar', SettingsStrings.webRepliesConfirmAr.tr()),
          field('confirm_en', SettingsStrings.webRepliesConfirmEn.tr()),
          field('decline_ar', SettingsStrings.webRepliesDeclineAr.tr()),
          field('decline_en', SettingsStrings.webRepliesDeclineEn.tr()),
          field('booking', SettingsStrings.webRepliesBookingLink.tr(), long: false),
          field('map', SettingsStrings.webRepliesMapLink.tr(), long: false),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: AppButton(
              key: const ValueKey<String>('web_replies_save'),
              label: SettingsStrings.webRepliesSave.tr(),
              isLoading: widget.busy,
              onPressed: widget.busy || !changed ? null : _save,
            ),
          ),
        ],
      ),
    );
  }
}
