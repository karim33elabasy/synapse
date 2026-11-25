import 'package:flutter/material.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_glass.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';

/// The coloured square behind a section's icon: tells the sections apart at a glance.
class AppSectionIcon extends StatelessWidget {
  const AppSectionIcon(this.icon, {this.tone, super.key});

  final IconData icon;

  /// Icon colour on its soft fill; null is the primary colour.
  final TagColors? tone;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final TagColors t = tone ?? (fg: c.primary, bg: c.primarySoft);
    return Container(
      width: AppSizes.s32,
      height: AppSizes.s32,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: tone == null ? c.primary.withValues(alpha: 0.12) : t.bg,
        borderRadius: BorderRadius.circular(AppSizes.rMd),
      ),
      child: Icon(icon, size: AppSizes.iconDesktop, color: t.fg),
    );
  }
}

/// A section's header: icon badge, title, what is beside it, and a line under it, so where one
/// section starts and what it is about is clear from across the desk.
class AppSectionHeader extends StatelessWidget {
  const AppSectionHeader({required this.title, this.icon, this.tone, this.trailing, super.key});

  final Widget title;
  final IconData? icon;
  final TagColors? tone;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          spacing: AppSizes.s12,
          children: <Widget>[
            if (icon != null) AppSectionIcon(icon!, tone: tone),
            Expanded(child: title),
            ?trailing,
          ],
        ),
        const SizedBox(height: AppSizes.s12),
        Container(height: 1, color: c.border),
      ],
    );
  }
}

/// A glass panel with a border and a long soft shadow (depth level 1). With [hero] it draws the
/// brand gradient thread along its top edge: one hero card per screen (FR-030).
class AppCard extends StatelessWidget {
  const AppCard({
    required this.child,
    this.padding = const EdgeInsets.all(AppSizes.s20),
    this.hero = false,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  /// Draws the gradient thread; at most one per screen (checked in debug).
  final bool hero;

  @override
  Widget build(BuildContext context) {
    final Widget card = AppGlass(thread: hero, padding: padding, child: child);
    return hero ? HeroThreadGuard(child: card) : card;
  }
}

/// Debug check: one gradient thread per route (FR-030). A second hero card on the same route
/// reports a [FlutterError] in debug builds; nothing happens in release builds.
class HeroThreadGuard extends StatefulWidget {
  const HeroThreadGuard({required this.child, super.key});

  final Widget child;

  @override
  State<HeroThreadGuard> createState() => _HeroThreadGuardState();
}

class _HeroThreadGuardState extends State<HeroThreadGuard> {
  static final Expando<Set<_HeroThreadGuardState>> _perRoute = Expando<Set<_HeroThreadGuardState>>(
    'heroThreads',
  );
  Object? _route;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    assert(() {
      _release();
      final Object? route = ModalRoute.of(context);
      if (route != null) {
        final Set<_HeroThreadGuardState> set = _perRoute[route] ??= <_HeroThreadGuardState>{};
        set.add(this);
        _route = route;
        // After the frame, so a hero card that is replaced by a rebuilt one (a theme or language
        // switch) is not counted twice.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          set.removeWhere((_HeroThreadGuardState g) => !g.mounted);
          if (set.length > 1) {
            FlutterError.reportError(
              FlutterErrorDetails(
                exception: FlutterError('A screen shows more than one AppCard(hero: true).'),
                library: 'synapse',
              ),
            );
          }
        });
      }
      return true;
    }());
  }

  void _release() {
    final Object? route = _route;
    if (route != null) {
      _perRoute[route]?.remove(this);
      _route = null;
    }
  }

  @override
  void dispose() {
    assert(() {
      _release();
      return true;
    }());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// A titled card: section header with an optional action, then content.
class AppSection extends StatelessWidget {
  const AppSection({
    required this.title,
    required this.child,
    this.icon,
    this.action,
    this.help,
    this.description,
    super.key,
  });

  final String title;
  final Widget child;
  final IconData? icon;
  final Widget? action;

  /// The explanation behind the info icon after the title.
  final String? help;

  /// The always-visible line under the title: what this group of settings is used for.
  final String? description;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          AppSectionHeader(
            icon: icon,
            trailing: action,
            title: Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppInfoLabel(
                label: title,
                help: help,
                description: description,
                style: context.type.subtitle.copyWith(color: c.textPrimary),
              ),
            ),
          ),
          const SizedBox(height: AppSizes.s16),
          child,
        ],
      ),
    );
  }
}
