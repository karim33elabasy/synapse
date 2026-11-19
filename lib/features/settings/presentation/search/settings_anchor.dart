import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_motion.dart';
import 'package:synapse/core/theme/app_sizes.dart';

/// A request from the settings search: "show this option". The page that holds the anchor
/// scrolls it into view and lights it up once.
class SettingsJumpRequest {
  SettingsJumpRequest(this.anchor) : at = DateTime.now();

  final String anchor;
  final DateTime at;
}

/// Where the settings search asks a page to scroll to.
abstract class SettingsJump {
  /// A request older than this is ignored (the option was not on the page the member reached).
  static const Duration _ttl = Duration(seconds: 5);

  static final ValueNotifier<SettingsJumpRequest?> request = ValueNotifier<SettingsJumpRequest?>(
    null,
  );

  static void to(String anchor) => request.value = SettingsJumpRequest(anchor);

  /// True (and the request is used up) when [anchor] is the option asked for.
  static bool take(String anchor) {
    final SettingsJumpRequest? r = request.value;
    if (r == null || r.anchor != anchor) {
      return false;
    }
    request.value = null;
    return DateTime.now().difference(r.at) <= _ttl;
  }
}

/// Marks one option or section of a settings page, so the settings search can scroll to it and
/// light it briefly. The ids live in `settings_search_index.dart`.
class SettingsAnchor extends StatefulWidget {
  /// Keyed by [id], so the section keeps its state when a line appears above it.
  SettingsAnchor({required this.id, required this.child}) : super(key: ValueKey<String>(id));

  final String id;
  final Widget child;

  @override
  State<SettingsAnchor> createState() => _SettingsAnchorState();
}

class _SettingsAnchorState extends State<SettingsAnchor> {
  static const Duration _lit = Duration(milliseconds: 1600);

  bool _on = false;
  Timer? _off;

  @override
  void initState() {
    super.initState();
    SettingsJump.request.addListener(_check);
    _check();
  }

  @override
  void dispose() {
    SettingsJump.request.removeListener(_check);
    _off?.cancel();
    super.dispose();
  }

  void _check() {
    if (SettingsJump.take(widget.id)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _reveal());
    }
  }

  void _reveal() {
    if (!mounted) {
      return;
    }
    unawaited(
      Scrollable.ensureVisible(
        context,
        alignment: 0.1,
        duration: AppMotion.of(context, AppMotion.gentle),
        curve: AppMotion.easeOut,
      ),
    );
    setState(() => _on = true);
    _off?.cancel();
    _off = Timer(_lit, () {
      if (mounted) {
        setState(() => _on = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return AnimatedContainer(
      key: ValueKey<String>('settings_anchor_${widget.id}'),
      duration: AppMotion.of(context, AppMotion.gentle),
      curve: AppMotion.easeOut,
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppSizes.r12),
        border: Border.all(color: _on ? c.primary : AppColors.transparent, width: 2),
      ),
      child: widget.child,
    );
  }
}
