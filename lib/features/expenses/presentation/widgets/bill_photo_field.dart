import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:file_selector/file_selector.dart' as fs;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart' as ip;
import 'package:synapse/core/files/photo_shrink.dart';
import 'package:synapse/core/strings/expense_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_logger.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';

/// The bill photo of an expense (specs/014 US6). On a tablet or phone: "Take a photo" (the camera)
/// and "Choose from gallery"; on a PC: "Choose a file" (JPG or PNG). The picture is shrunk, kept on
/// this PC through [keep], and shown as a thumbnail with "Remove". Nothing here needs the internet.
class BillPhotoField extends StatefulWidget {
  const BillPhotoField({
    required this.localPath,
    required this.onChanged,
    required this.keep,
    super.key,
  });

  /// The kept photo, or null.
  final String? localPath;

  /// The new kept photo's path, or null when it was removed.
  final ValueChanged<String?> onChanged;

  /// Keeps shrunk JPEG bytes on this PC and returns the file's path.
  final Future<String> Function(Uint8List bytes) keep;

  /// Android and iOS take pictures with the camera; every other system picks a file.
  static bool get hasCamera =>
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  @override
  State<BillPhotoField> createState() => _BillPhotoFieldState();
}

class _BillPhotoFieldState extends State<BillPhotoField> {
  bool _busy = false;
  String? _messageKey;

  Future<void> _take(ip.ImageSource source) async {
    try {
      final ip.XFile? f = await ip.ImagePicker().pickImage(source: source);
      if (f != null) {
        await _use(await f.readAsBytes());
      }
    } on Object catch (e) {
      // A refused camera permission, no camera app, or the system said no: a plain sentence.
      AppLogger.warn('bill photo: picker failed (${e.runtimeType})');
      _show(ExpenseStrings.photoCameraFailed);
    }
  }

  Future<void> _chooseFile() async {
    try {
      final fs.XFile? f = await fs.openFile(
        acceptedTypeGroups: const <fs.XTypeGroup>[
          fs.XTypeGroup(label: 'images', extensions: <String>['jpg', 'jpeg', 'png']),
        ],
      );
      if (f != null) {
        await _use(await f.readAsBytes());
      }
    } on Object catch (e) {
      AppLogger.warn('bill photo: file choice failed (${e.runtimeType})');
      _show(ExpenseStrings.photoNotImage);
    }
  }

  Future<void> _use(Uint8List bytes) async {
    setState(() {
      _busy = true;
      _messageKey = null;
    });
    final PhotoShrinkResult r = await PhotoShrink.shrink(bytes);
    final Uint8List? jpg = r.bytes;
    if (jpg == null) {
      _show(
        r.problem == PhotoShrinkProblem.tooLarge
            ? ExpenseStrings.photoTooLarge
            : ExpenseStrings.photoNotImage,
      );
      return;
    }
    final String path = await widget.keep(jpg);
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    widget.onChanged(path);
  }

  void _show(String key) {
    if (mounted) {
      setState(() {
        _busy = false;
        _messageKey = key;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final String? path = widget.localPath;
    return Column(
      key: const ValueKey<String>('bill_photo'),
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSizes.s8,
      children: <Widget>[
        Row(
          spacing: AppSizes.s4,
          children: <Widget>[
            Text(
              ExpenseStrings.photoAdd.tr(),
              style: context.type.label.copyWith(color: c.textPrimary),
            ),
            AppInfoTip(body: ExpenseStrings.photoHelp.tr()),
          ],
        ),
        if (path != null)
          Row(
            spacing: AppSizes.s12,
            children: <Widget>[
              ClipRRect(
                borderRadius: BorderRadius.circular(AppSizes.rSm),
                child: Image.file(
                  File(path),
                  key: const ValueKey<String>('bill_photo_thumb'),
                  width: 72,
                  height: 72,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Icon(AppIcons.error, color: c.textMuted),
                ),
              ),
              AppButton(
                key: const ValueKey<String>('bill_photo_remove'),
                label: ExpenseStrings.photoRemove.tr(),
                variant: AppButtonVariant.ghost,
                icon: AppIcons.close,
                onPressed: () => widget.onChanged(null),
              ),
            ],
          )
        else if (_busy)
          Text(
            ExpenseStrings.photoWorking.tr(),
            style: context.type.caption.copyWith(color: c.textMuted),
          )
        else
          Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            children: <Widget>[
              if (BillPhotoField.hasCamera) ...<Widget>[
                AppButton(
                  key: const ValueKey<String>('bill_photo_camera'),
                  label: ExpenseStrings.photoTake.tr(),
                  variant: AppButtonVariant.secondary,
                  icon: AppIcons.camera,
                  onPressed: () => _take(ip.ImageSource.camera),
                ),
                AppButton(
                  key: const ValueKey<String>('bill_photo_gallery'),
                  label: ExpenseStrings.photoGallery.tr(),
                  variant: AppButtonVariant.ghost,
                  onPressed: () => _take(ip.ImageSource.gallery),
                ),
              ] else
                AppButton(
                  key: const ValueKey<String>('bill_photo_file'),
                  label: ExpenseStrings.photoFile.tr(),
                  variant: AppButtonVariant.secondary,
                  icon: AppIcons.fileImport,
                  onPressed: _chooseFile,
                ),
            ],
          ),
        if (_messageKey != null)
          Text(_messageKey!.tr(), style: context.type.caption.copyWith(color: c.danger)),
      ],
    );
  }
}
