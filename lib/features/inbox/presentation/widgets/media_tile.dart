import 'dart:async';

import 'package:dartz/dartz.dart' show Either, Unit;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_conversation_tile.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_extras.dart';
import 'package:synapse/features/inbox/domain/entities/message_entity.dart';
import 'package:synapse/features/inbox/domain/failures/inbox_failures.dart';
import 'package:synapse/features/inbox/presentation/widgets/inbox_labels.dart';

/// A photo, voice note, video or file in a bubble: its kind and type, and **Open**. The file is
/// fetched only on request; after 7 days (or when Meta says it is gone) it reads "No longer
/// available". A photo opens in a viewer here; anything else in the system's app.
class MediaTile extends StatefulWidget {
  const MediaTile({
    required this.message,
    required this.now,
    required this.fetch,
    required this.openExternally,
    super.key,
  });

  final MessageEntity message;
  final DateTime now;
  final Future<Either<Failure, MediaFile>> Function(String messageId) fetch;
  final Future<Either<Failure, Unit>> Function(MediaFile file) openExternally;

  @override
  State<MediaTile> createState() => _MediaTileState();
}

class _MediaTileState extends State<MediaTile> {
  bool _loading = false;
  bool _gone = false;

  Future<void> _open() async {
    setState(() => _loading = true);
    final Either<Failure, MediaFile> r = await widget.fetch(widget.message.id);
    if (!mounted) {
      return;
    }
    setState(() => _loading = false);
    await r.fold(
      (Failure f) async {
        if (f is MediaGoneFailure) {
          setState(() => _gone = true);
          return;
        }
        AppToast.show(
          context,
          message: f is NeedsInternetFailure
              ? InboxStrings.messageMediaOffline.tr()
              : InboxStrings.messageMediaFailed.tr(),
          tone: f is NeedsInternetFailure ? AppTone.info : AppTone.danger,
        );
      },
      (MediaFile file) async {
        if (file.isImage) {
          await showAppDialog<void>(context, builder: (_) => _ImageViewer(file: file));
          return;
        }
        final Either<Failure, Unit> opened = await widget.openExternally(file);
        if (mounted && opened.isLeft()) {
          AppToast.show(
            context,
            message: InboxStrings.messageMediaFailed.tr(),
            tone: AppTone.danger,
          );
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final MessageEntity m = widget.message;
    final AppMediaKind kind = InboxLabels.media(m.kind) ?? AppMediaKind.other;
    final bool gone = _gone || m.mediaGone(widget.now) || m.mediaId == null;
    final String type = (m.mediaMime ?? '').split('/').last.split(';').first.toUpperCase();
    return Container(
      padding: const EdgeInsets.all(AppSizes.s8),
      decoration: BoxDecoration(
        color: c.surfaceSunken,
        borderRadius: BorderRadius.circular(AppSizes.rMd),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSizes.s8,
        children: <Widget>[
          Icon(kind.icon, size: AppSizes.s24, color: c.textSecondary),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(kind.word, style: t.label.copyWith(color: c.textPrimary)),
                Text(
                  gone ? InboxStrings.messageMediaGone.tr() : type,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.caption.copyWith(color: c.textMuted),
                ),
              ],
            ),
          ),
          if (!gone)
            AppButton(
              label: _loading
                  ? InboxStrings.messageMediaLoading.tr()
                  : InboxStrings.messageOpen.tr(),
              variant: AppButtonVariant.secondary,
              isLoading: _loading,
              onPressed: _loading ? null : () => unawaited(_open()),
            ),
        ],
      ),
    );
  }
}

/// A photo shown in the app; nothing is saved. Esc or Close shuts it.
class _ImageViewer extends StatelessWidget {
  const _ImageViewer({required this.file});

  final MediaFile file;

  @override
  Widget build(BuildContext context) {
    final Size size = MediaQuery.sizeOf(context);
    return Center(
      child: Material(
        color: context.colors.surfaceRaised,
        borderRadius: BorderRadius.circular(AppSizes.rLg),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: size.width * 0.85, maxHeight: size.height * 0.85),
          child: Stack(
            children: <Widget>[
              InteractiveViewer(child: Image.memory(file.bytes, fit: BoxFit.contain)),
              PositionedDirectional(
                top: AppSizes.s8,
                end: AppSizes.s8,
                child: AppIconButton(
                  icon: AppIcons.close,
                  tooltip: CommonStrings.close.tr(),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
