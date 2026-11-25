import 'dart:async';
import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:synapse/core/strings/gallery_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/theme/effects/app_effects.dart';
import 'package:synapse/core/theme/effects/effects_governor.dart';
import 'package:synapse/core/theme/effects/frame_stats.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_search_overlay.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_table.dart';
import 'package:synapse/features/dev_gallery/presentation/sections/gallery_section.dart';

/// The frame meter (specs/020 FR-020 and FR-021): runs a scripted scenario on sample widgets and
/// shows how smoothly this PC draws it at the current effects level, so the owner can read the
/// numbers on a clinic PC without developer tools and paste them into a report.
class FrameMeterSection extends StatefulWidget {
  const FrameMeterSection({super.key});

  @override
  State<FrameMeterSection> createState() => _FrameMeterSectionState();
}

class _FrameMeterSectionState extends State<FrameMeterSection> {
  static const int _rows = 500;
  static const int _sheetOpens = 10;
  static const int _railSwitches = 10;
  static const List<IconData> _railIcons = <IconData>[
    AppIcons.calendar,
    AppIcons.user,
    AppIcons.chat,
    AppIcons.clock,
    AppIcons.search,
    AppIcons.settings,
    AppIcons.info,
    AppIcons.warning,
    AppIcons.sun,
    AppIcons.moon,
  ];

  final ScrollController _table = ScrollController();
  final FrameStats _stats = FrameStats(capacity: 100000);

  /// Frame start times while the scenario runs, for the dropped frames of the sheet opens.
  final List<Duration> _starts = <Duration>[];
  final List<int> _drops = <int>[];
  bool _running = false;
  bool _timing = false;
  bool _copied = false;
  int _rail = 0;
  String? _report;

  @override
  void initState() {
    super.initState();
    // A persistent frame callback cannot be removed; it does nothing while no scenario runs.
    SchedulerBinding.instance.addPersistentFrameCallback(_onFrame);
  }

  @override
  void dispose() {
    _stop();
    _table.dispose();
    super.dispose();
  }

  void _onTimings(List<ui.FrameTiming> timings) {
    for (final ui.FrameTiming t in timings) {
      _stats.add(EffectsGovernor.sampleOf(t));
    }
  }

  void _onFrame(Duration timeStamp) {
    if (_running && mounted) {
      _starts.add(timeStamp);
    }
  }

  void _stop() {
    if (_timing) {
      _timing = false;
      SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    }
  }

  /// Frames a 60 Hz screen missed between [from] and the end of [starts]: a gap between two
  /// frames of more than one refresh and a half counts as the refreshes it swallowed.
  int _droppedSince(int from) {
    int dropped = 0;
    for (int i = from + 1; i < _starts.length; i++) {
      final double gap = (_starts[i] - _starts[i - 1]).inMicroseconds / 1000;
      if (gap > 25) {
        dropped += (gap / 16.667).round() - 1;
      }
    }
    return dropped;
  }

  Future<void> _pause(int ms) => Future<void>.delayed(Duration(milliseconds: ms));

  Future<void> _run() async {
    setState(() {
      _running = true;
      _copied = false;
      _report = null;
    });
    _stats.clear();
    _starts.clear();
    _drops.clear();
    _timing = true;
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
    try {
      // 1. Scroll the 500-row table down and up, twice.
      for (int i = 0; i < 2 && mounted; i++) {
        if (_table.hasClients) {
          await _table.animateTo(
            _table.position.maxScrollExtent,
            duration: const Duration(seconds: 2),
            curve: Curves.linear,
          );
          await _table.animateTo(0, duration: const Duration(seconds: 2), curve: Curves.linear);
        }
      }
      // 2. Open and close a side sheet ten times.
      for (int i = 0; i < _sheetOpens; i++) {
        if (!mounted) {
          break;
        }
        final int mark = _starts.length;
        unawaited(
          showAppSideSheet<void>(
            context,
            builder: (BuildContext sheet) => AppSideSheet(
              title: GalleryStrings.frameMeter.tr(),
              closeTooltip: GalleryStrings.frameMeter.tr(),
              onCloseRequested: () => Navigator.of(sheet).pop(),
              child: Text(GalleryStrings.frameMeterIntro.tr()),
            ),
          ),
        );
        await _pause(700);
        _drops.add(_droppedSince(mark));
        if (mounted) {
          Navigator.of(context, rootNavigator: true).pop();
        }
        await _pause(500);
      }
      // 3. Switch ten items of a sample rail.
      for (int i = 0; i < _railSwitches && mounted; i++) {
        setState(() => _rail = (i + 1) % _railIcons.length);
        await _pause(320);
      }
      // 4. Open the search overlay.
      if (mounted) {
        unawaited(
          // ignore: use_build_context_synchronously
          showGeneralDialog<void>(
            context: context,
            barrierDismissible: true,
            barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
            barrierColor: context.colors.scrim,
            transitionDuration: const Duration(milliseconds: 120),
            pageBuilder: (BuildContext dialog, _, _) => AppSearchOverlay(
              placeholder: GalleryStrings.frameMeter.tr(),
              items: const <SearchOverlayItem>[],
              onQuery: (_) {},
              onSelect: (_) {},
              onClose: () => Navigator.of(dialog).pop(),
            ),
          ),
        );
        await _pause(900);
        if (mounted) {
          Navigator.of(context, rootNavigator: true).pop();
        }
      }
      // The engine reports timings in batches: give the last one time to arrive.
      await _pause(1500);
    } finally {
      _stop();
      if (mounted) {
        setState(() {
          _running = false;
          _report = _buildReport();
        });
      }
    }
  }

  String _sampleLabel(int i) => '${GalleryStrings.sampleName.tr()} ${i + 1}';

  String _sampleCode(int i) => 'LOC-A-${(i + 1).toString().padLeft(6, '0')}';

  String _ms(Duration d) => (d.inMicroseconds / 1000).toStringAsFixed(1);

  String _buildReport() {
    if (_stats.isEmpty) {
      return GalleryStrings.frameMeterNone.tr();
    }
    final int over = (_stats.shareOverBudget * 100).round();
    final double perOpen = _drops.isEmpty
        ? 0
        : _drops.reduce((int a, int b) => a + b) / _drops.length;
    return <String>[
      GalleryStrings.frameMeterLevel.tr(args: <String>[AppEffects.of(context).level.value]),
      GalleryStrings.frameMeterBuild.tr(
        args: <String>[_ms(_stats.p50Build), _ms(_stats.p90Build), _ms(_stats.p99Build)],
      ),
      GalleryStrings.frameMeterRaster.tr(
        args: <String>[_ms(_stats.p50Raster), _ms(_stats.p90Raster), _ms(_stats.p99Raster)],
      ),
      GalleryStrings.frameMeterOver.tr(args: <String>['$over', '${_stats.count}']),
      GalleryStrings.frameMeterDropped.tr(args: <String>[perOpen.toStringAsFixed(1)]),
    ].join('\n');
  }

  Future<void> _copy() async {
    final String? report = _report;
    if (report == null) {
      return;
    }
    await Clipboard.setData(ClipboardData(text: report));
    if (mounted) {
      setState(() => _copied = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final String? report = _report;
    return GallerySection(
      title: GalleryStrings.frameMeter.tr(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(GalleryStrings.frameMeterIntro.tr(), style: t.body.copyWith(color: c.textSecondary)),
          const SizedBox(height: AppSizes.s12),
          Text(
            GalleryStrings.frameMeterLevel.tr(args: <String>[AppEffects.of(context).level.value]),
            style: t.label.copyWith(color: c.textPrimary),
          ),
          const SizedBox(height: AppSizes.s12),
          Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              AppButton(
                label: _running
                    ? GalleryStrings.frameMeterRunning.tr()
                    : GalleryStrings.frameMeterRun.tr(),
                onPressed: _running ? null : _run,
              ),
              AppButton(
                label: GalleryStrings.frameMeterCopy.tr(),
                variant: AppButtonVariant.secondary,
                onPressed: report == null || _running ? null : _copy,
              ),
              if (_copied)
                Text(
                  GalleryStrings.frameMeterCopied.tr(),
                  style: t.caption.copyWith(color: c.success),
                ),
            ],
          ),
          if (report != null) ...<Widget>[
            const SizedBox(height: AppSizes.s12),
            SelectableText(
              report,
              textDirection: ui.TextDirection.ltr,
              style: t.body.copyWith(color: c.textPrimary),
            ),
          ],
          const SizedBox(height: AppSizes.s16),
          SizedBox(
            height: 260,
            child: AppTable<int>(
              items: List<int>.generate(_rows, (int i) => i),
              idOf: (int i) => 'row-$i',
              onOpen: (_) {},
              scrollController: _table,
              columns: <AppTableColumn<int>>[
                AppTableColumn<int>(
                  label: GalleryStrings.sampleName.tr(),
                  flex: 2,
                  cell: (_, int i) => Text(_sampleLabel(i)),
                ),
                AppTableColumn<int>(
                  label: '#',
                  endAligned: true,
                  cell: (_, int i) => Text(_sampleCode(i)),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSizes.s16),
          Row(
            spacing: AppSizes.s8,
            children: <Widget>[
              for (int i = 0; i < _railIcons.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 240),
                  width: AppSizes.s40,
                  height: AppSizes.s40,
                  decoration: BoxDecoration(
                    color: i == _rail ? c.primarySoft : c.surfaceSunken,
                    borderRadius: BorderRadius.circular(AppSizes.rMd),
                  ),
                  child: Icon(
                    _railIcons[i],
                    size: AppSizes.iconDesktop,
                    color: i == _rail ? c.accent : c.textMuted,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
