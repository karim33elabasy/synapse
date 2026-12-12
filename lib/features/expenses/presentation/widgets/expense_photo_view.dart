import 'dart:async';
import 'dart:typed_data';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/files/file_opener.dart';
import 'package:synapse/core/files/image_compress.dart';
import 'package:synapse/core/files/kept_image.dart';
import 'package:synapse/core/files/upload_queue.dart';
import 'package:synapse/core/strings/expense_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:url_launcher/url_launcher.dart';

/// The bill photo of an expense, for its details (specs/014 T036): the copy on this PC while it
/// waits to go up, else the clinic's copy through a short-lived link (online), else
/// "On PC {}, not uploaded yet".
class ExpensePhotoView extends StatefulWidget {
  const ExpensePhotoView({
    required this.expenseId,
    required this.photoPath,
    required this.uploads,
    this.pcName = '',
    this.height = 220,
    super.key,
  });

  final String expenseId;

  /// `<org>/expenses/<id>.jpg` in the bucket.
  final String photoPath;
  final UploadQueue uploads;

  /// The PC that recorded the expense, for "not uploaded yet".
  final String pcName;
  final double height;

  @override
  State<ExpensePhotoView> createState() => _ExpensePhotoViewState();
}

class _ExpensePhotoViewState extends State<ExpensePhotoView> {
  StreamSubscription<bool>? _pending;
  StreamSubscription<({int attempts, String? error})?>? _stateSub;
  ({int attempts, String? error})? _state;
  String? _local;
  String? _url;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _pending = widget.uploads.watchPending(widget.expenseId).listen((_) => unawaited(_load()));
    _stateSub = widget.uploads
        .watchState(widget.expenseId)
        .listen((({int attempts, String? error})? s) => setState(() => _state = s));
  }

  @override
  void didUpdateWidget(ExpensePhotoView old) {
    super.didUpdateWidget(old);
    if (old.expenseId != widget.expenseId || old.photoPath != widget.photoPath) {
      unawaited(_pending?.cancel());
      setState(() {
        _local = null;
        _url = null;
        _loading = true;
      });
      _pending = widget.uploads.watchPending(widget.expenseId).listen((_) => unawaited(_load()));
    }
  }

  Future<void> _load() async {
    final String? local = await widget.uploads.localPathFor(widget.expenseId);
    final String? url = local != null
        ? null
        : (_url ?? await widget.uploads.signedUrl(widget.photoPath));
    if (mounted) {
      setState(() {
        _local = local;
        _url = url;
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    unawaited(_pending?.cancel());
    unawaited(_stateSub?.cancel());
    super.dispose();
  }

  /// Opens the PDF: the copy on this PC from its bytes (no file path, so the web build works too), else the link.
  Future<void> _openPdf() async {
    final String? local = _local;
    if (local != null) {
      final Uint8List? bytes = await UploadQueue.readKept(local);
      if (bytes != null) {
        await FileOpener.open(bytes, name: 'bill.pdf', mime: ImageCompress.pdf);
        return;
      }
    }
    final String? url = _url;
    if (url != null) {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    }
  }

  Widget _missing(BuildContext context) {
    final AppColors c = context.colors;
    final String text = widget.pcName.isEmpty
        ? ExpenseStrings.photoNotUploadedAnyPc.tr()
        : ExpenseStrings.photoNotUploaded.tr(args: <String>[widget.pcName]);
    return Row(
      key: const ValueKey<String>('expense_photo_missing'),
      spacing: AppSizes.s8,
      children: <Widget>[
        Icon(AppIcons.image, size: 18, color: c.textMuted),
        Expanded(
          child: Text(text, style: context.type.caption.copyWith(color: c.textSecondary)),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return SizedBox(
        height: widget.height / 3,
        child: const Center(child: CircularProgressIndicator()),
      );
    }
    final bool isPdf = widget.photoPath.toLowerCase().endsWith('.pdf');
    final Widget? image = isPdf && (_local != null || _url != null)
        ? Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton(
              key: const ValueKey<String>('expense_photo_open_pdf'),
              label: ExpenseStrings.photoOpenPdf.tr(),
              icon: AppIcons.file,
              variant: AppButtonVariant.secondary,
              onPressed: () => unawaited(_openPdf()),
            ),
          )
        : _local != null
        ? KeptImage(path: _local!, height: widget.height)
        : _url != null
        ? Image.network(
            _url!,
            height: widget.height,
            fit: BoxFit.contain,
            errorBuilder: (BuildContext context, _, _) => _missing(context),
          )
        : null;
    if (image == null) {
      return _missing(context);
    }
    // The upload status is always visible (review C item 18): waiting or failed on this PC, or up.
    final ({int attempts, String? error})? st = _state;
    // A full clinic storage is told plainly (spec 025); the expense itself is already saved.
    final int? fullMb = UploadQueue.quotaMegabytes(st?.error);
    final String status = st == null
        ? ExpenseStrings.photoStateUploaded.tr()
        : (fullMb != null
              ? ExpenseStrings.photoQuota.tr(args: <String>['$fullMb'])
              : st.error != null && st.error!.isNotEmpty
              ? ExpenseStrings.photoStateFailed.tr(args: <String>[st.error!])
              : ExpenseStrings.photoStateWaiting.tr(args: <String>['${st.attempts + 1}']));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSizes.s4,
      children: <Widget>[
        ClipRRect(
          key: const ValueKey<String>('expense_photo'),
          borderRadius: BorderRadius.circular(AppSizes.rSm),
          child: image,
        ),
        Text(
          status,
          key: const ValueKey<String>('expense_photo_status'),
          style: context.type.caption.copyWith(
            color: st?.error != null ? context.colors.danger : context.colors.textSecondary,
          ),
        ),
      ],
    );
  }
}
