import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/widgets/app_reason_dialog.dart';

/// "Why stop messages?" before "Do not message" is switched on (the Inbox's person pane and the
/// profile). Returns the reason, or null when cancelled. Switching it off asks nothing.
Future<String?> askDoNotMessageReason(BuildContext context) => showAppReasonDialog(
  context,
  title: InboxStrings.personDoNotMessageTitle.tr(),
  body: InboxStrings.personDoNotMessageDesc.tr(),
  presets: const <String>[],
  confirmLabel: InboxStrings.personDoNotMessageSave.tr(),
  cancelLabel: CommonStrings.cancel.tr(),
  typedLabel: InboxStrings.personDoNotMessageReason.tr(),
);
