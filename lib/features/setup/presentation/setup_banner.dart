import 'dart:async';

import 'package:dartz/dartz.dart' show Either;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/db/practice_sandbox.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/setup_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/features/setup/domain/setup_status.dart';
import 'package:synapse/features/setup/domain/setup_usecases.dart';
import 'package:synapse/features/setup/presentation/setup_texts.dart';

/// While the owner has not pressed "I finished the setup", a slim bar above every screen shows how far the
/// clinic's setup has come, names what is still missing, and brings them back to the guide with one
/// button. Leaving a step's screen never loses the guide: it opens on the page they left, or on the
/// next one when that page is now done.
class SetupBanner extends StatefulWidget {
  const SetupBanner({
    required this.location,
    required this.child,
    this.watchUsecase,
    this.finishUsecase,
    this.access = const SetupAccess(),
    super.key,
  });

  /// The current path: the bar is hidden on the guide itself.
  final String location;

  /// Null when the member may not set up the clinic: the bar never shows.
  final WatchSetupStatusUsecase? watchUsecase;
  final SetSetupDismissedUsecase? finishUsecase;

  /// What the member may set up: only those pages are counted.
  final SetupAccess access;
  final Widget child;

  @override
  State<SetupBanner> createState() => _SetupBannerState();
}

class _SetupBannerState extends State<SetupBanner> {
  StreamSubscription<Either<Failure, SetupStatus>>? _sub;
  SetupStatus? _status;

  @override
  void initState() {
    super.initState();
    _sub = widget.watchUsecase?.call(params: const NoParams()).listen((
      Either<Failure, SetupStatus> r,
    ) {
      r.fold((_) {}, (SetupStatus s) {
        if (mounted) {
          setState(() => _status = s);
        }
      });
    });
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final SetupStatus? s = _status;
    final bool show =
        s != null &&
        !s.dismissed &&
        !s.reviewMode &&
        !PracticeSandbox.active.value &&
        widget.location != AppRoutes.setup;
    if (!show) {
      return widget.child;
    }
    final AppColors c = context.colors;
    final List<SetupPage> pages = <SetupPage>[
      for (final SetupPage p in widget.access.pages)
        if (p != SetupPage.finish) p,
    ];
    final List<SetupPage> missing = s.missing(pages);
    final int done = pages.where(s.isPageDone).length;
    final SetupPage next = s.firstMissing(widget.access.pages);
    final String detail = missing.isEmpty
        ? SetupStrings.allDone.tr()
        : SetupStrings.bannerMissing.tr(
            args: <String>[
              missing.map((SetupPage p) => SetupPageTexts.of(p).name.tr()).join(' · '),
            ],
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          key: const ValueKey<String>('setup_banner'),
          margin: const EdgeInsetsDirectional.only(bottom: AppSizes.s12),
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSizes.s16,
            vertical: AppSizes.s8,
          ),
          decoration: BoxDecoration(
            color: c.primarySoft,
            borderRadius: BorderRadius.circular(AppSizes.rMd),
            border: Border.all(color: c.primary),
          ),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSizes.s12,
            runSpacing: AppSizes.s8,
            children: <Widget>[
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: AppSizes.s8,
                children: <Widget>[
                  Icon(AppIcons.checkCircle, size: 18, color: c.primary),
                  Flexible(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          SetupStrings.bannerText.counted(
                            pages.length,
                            args: <String>['$done', '${pages.length}'],
                          ),
                          style: context.type.bodyStrong.copyWith(color: c.textPrimary),
                        ),
                        Text(
                          detail,
                          key: const ValueKey<String>('setup_banner_missing'),
                          style: context.type.caption.copyWith(color: c.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: AppSizes.s8,
                children: <Widget>[
                  if (widget.finishUsecase != null)
                    AppButton(
                      key: const ValueKey<String>('setup_banner_finish'),
                      label: SetupStrings.finish.tr(),
                      variant: AppButtonVariant.ghost,
                      onPressed: () => unawaited(widget.finishUsecase!(params: true)),
                    ),
                  AppButton(
                    key: const ValueKey<String>('setup_banner_continue'),
                    label: next == SetupPage.finish
                        ? SetupStrings.bannerContinue.tr()
                        : SetupStrings.bannerNext.tr(
                            args: <String>[SetupPageTexts.of(next).name.tr()],
                          ),
                    onPressed: () => context.go('${AppRoutes.setup}?page=${next.wire}'),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(child: widget.child),
      ],
    );
  }
}
