import 'package:easy_localization/easy_localization.dart';
import 'package:file_selector/file_selector.dart' as fs;
import 'package:flutter/widgets.dart';
import 'package:synapse/core/files/image_compress.dart';
import 'package:synapse/core/strings/inbox_team_strings.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/ai_agent/data/ai_agent_remote.dart';

/// "Attach" in the inbox composer (specs/028 round 2): the person picks a photo or a PDF, it is made small by the
/// shared compressor (works on web too: bytes only, no file path), and the server sends it on WhatsApp or Messenger
/// inside the 24-hour window. Toasts say why when it did not go.
Future<void> pickAndSendAttachment(
  BuildContext context,
  AiAgentRemote remote,
  String conversationId,
) async {
  void toast(String key) {
    if (context.mounted) {
      AppToast.show(context, message: key.tr(), tone: AppTone.danger);
    }
  }

  final fs.XFile? f = await fs.openFile(
    acceptedTypeGroups: const <fs.XTypeGroup>[
      fs.XTypeGroup(label: 'files', extensions: <String>['jpg', 'jpeg', 'png', 'webp', 'pdf']),
    ],
  );
  if (f == null) {
    return;
  }
  final CompressResult r = await ImageCompress.run(await f.readAsBytes());
  if (!r.isOk) {
    toast(
      r.problem == CompressProblem.tooLarge
          ? InboxTeamStrings.attachBig
          : InboxTeamStrings.attachBad,
    );
    return;
  }
  final bool pdf = r.contentType == ImageCompress.pdf;
  final String? code = await remote.sendMedia(
    conversationId: conversationId,
    kind: pdf ? 'document' : 'image',
    mime: r.contentType,
    filename: pdf ? 'document.pdf' : 'photo.${r.extension}',
    bytes: r.bytes!,
  );
  if (code == null) {
    return;
  }
  toast(switch (code) {
    'window_closed' => InboxTeamStrings.attachWindow,
    'media_channel' => InboxTeamStrings.attachChannel,
    'too_large' => InboxTeamStrings.attachBig,
    _ => InboxTeamStrings.attachFailed,
  });
}
