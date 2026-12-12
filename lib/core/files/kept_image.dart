import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:synapse/core/files/upload_queue.dart';

/// A picture kept on this PC (or, on the web, in memory) while it waits to go up, shown from its bytes so it works
/// on every platform (specs/031 W-09: `Image.file` throws on the web). [errorBuilder] shows when the copy is gone.
class KeptImage extends StatefulWidget {
  const KeptImage({
    required this.path,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
    this.errorBuilder,
    super.key,
  });

  /// The kept file's path as `UploadQueue.keep` returned it.
  final String path;
  final double? width;
  final double? height;
  final BoxFit fit;
  final WidgetBuilder? errorBuilder;

  @override
  State<KeptImage> createState() => _KeptImageState();
}

class _KeptImageState extends State<KeptImage> {
  late Future<Uint8List?> _bytes = UploadQueue.readKept(widget.path);

  @override
  void didUpdateWidget(KeptImage old) {
    super.didUpdateWidget(old);
    if (old.path != widget.path) {
      _bytes = UploadQueue.readKept(widget.path);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List?>(
      future: _bytes,
      builder: (BuildContext context, AsyncSnapshot<Uint8List?> s) {
        final Uint8List? data = s.data;
        if (data == null) {
          if (s.connectionState != ConnectionState.done) {
            return SizedBox(width: widget.width, height: widget.height);
          }
          return widget.errorBuilder?.call(context) ??
              SizedBox(width: widget.width, height: widget.height);
        }
        return Image.memory(
          data,
          width: widget.width,
          height: widget.height,
          fit: widget.fit,
          errorBuilder: (BuildContext c, _, _) =>
              widget.errorBuilder?.call(c) ?? SizedBox(width: widget.width, height: widget.height),
        );
      },
    );
  }
}
