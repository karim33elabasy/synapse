import 'dart:async';

import 'package:dartz/dartz.dart' show Either, Unit;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/settings_strings.dart';
import 'package:synapse/core/strings/setup_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/core/widgets/hairline/hairline_figure.dart';
import 'package:synapse/features/settings/presentation/manager/clinic_rules_cubit.dart';
import 'package:synapse/features/settings/presentation/widgets/settings_back_button.dart';
import 'package:synapse/features/setup/domain/clinic_kind.dart';
import 'package:synapse/features/setup/domain/setup_status.dart';
import 'package:synapse/features/setup/domain/setup_usecases.dart';
import 'package:synapse/features/setup/presentation/pages/setup_page_body.dart';
import 'package:synapse/features/setup/presentation/setup_texts.dart';
import 'package:synapse/features/setup/presentation/widgets/setup_page_frame.dart';

class SetupCubit extends StreamCubit<SetupStatus> {
  SetupCubit({
    required this.watchUsecase,
    required this.dismissUsecase,
    required this.setPageUsecase,
    required this.acceptUsecase,
    required this.finishUsecase,
    required this.setKindUsecase,
  });

  final WatchSetupStatusUsecase watchUsecase;
  final SetSetupDismissedUsecase dismissUsecase;
  final SetSetupPageUsecase setPageUsecase;
  final AcceptSetupDefaultUsecase acceptUsecase;
  final FinishSetupUsecase finishUsecase;
  final SetClinicKindUsecase setKindUsecase;

  void watch() => listenTo(watchUsecase(params: const NoParams()));

  Future<Either<Failure, Unit>> dismiss() => dismissUsecase(params: true);

  Future<Either<Failure, Unit>> reopen() => dismissUsecase(params: false);

  /// The guide opens on [page] next time (this PC).
  Future<Either<Failure, Unit>> remember(SetupPage page) => setPageUsecase(params: page);

  /// Next on a page that already has its recommended setting.
  Future<Either<Failure, Unit>> accept(SetupPage page) => acceptUsecase(params: page);

  Future<Either<Failure, Unit>> finish() => finishUsecase(params: const NoParams());

  Future<Either<Failure, Unit>> setKind(ClinicKind kind) => setKindUsecase(params: kind);
}

/// The setup guide: nine pages in the Master Plan order, one plain question each, walked with Back
/// and Next. Progress is the clinic's, so it resumes on any PC; once finished it opens in review
/// mode where each page shows and edits what is saved.
class SetupScreen extends StatefulWidget {
  const SetupScreen({this.access = const SetupAccess(), this.initialPage, super.key});

  /// What the member may set up: pages they may not change are left out.
  final SetupAccess access;

  /// The page to open (`?page=`), for example from the bar above every screen.
  final SetupPage? initialPage;

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  SetupPage? _page;

  @override
  void initState() {
    super.initState();
    _page = widget.initialPage;
  }

  void _goTo(SetupPage page) {
    setState(() => _page = page);
    unawaited(context.read<SetupCubit>().remember(page));
  }

  void _next(SetupStatus s, List<SetupPage> pages, SetupPage page) {
    final (String, List<String>)? hint = setupMissingHint(page, s);
    if (hint != null) {
      AppToast.show(context, message: trCounted(hint.$1, hint.$2), tone: AppTone.warning);
    }
    if (page.hasDefault && !s.isPageDone(page)) {
      unawaited(_report(context.read<SetupCubit>().accept(page)));
    }
    final int at = pages.indexOf(page);
    if (at + 1 < pages.length) {
      _goTo(pages[at + 1]);
    }
  }

  /// Shows a refusal from the server (a waiting offline change is not a failure).
  Future<void> _report(Future<Either<Failure, Unit>> action) async {
    final Either<Failure, Unit> r = await action;
    if (!mounted) {
      return;
    }
    r.fold(
      (Failure f) => AppToast.show(context, message: f.messageKey.tr(), tone: AppTone.danger),
      (_) {},
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SetupCubit, StreamState<SetupStatus>>(
      builder: (BuildContext context, StreamState<SetupStatus> state) {
        if (state is! SuccessStreamState<SetupStatus>) {
          return const AppSkeleton(rows: 5);
        }
        final SetupStatus s = state.data;
        final List<SetupPage> pages = widget.access.pages;
        SetupPage page = _page ??= s.reviewMode ? pages.first : s.resume(pages);
        if (!pages.contains(page)) {
          page = _page = pages.first;
        }
        final int at = pages.indexOf(page);
        final bool review = s.reviewMode;
        final (String, List<String>)? hint = review ? null : setupMissingHint(page, s);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AppPageHeader(
              leading: const SettingsBackButton(),
              title: (review ? SetupStrings.reviewTitle : SetupStrings.title).tr(),
              subtitle: review
                  ? SetupStrings.reviewSubtitle.tr()
                  : SetupStrings.stepOfDuration.tr(args: <String>['${at + 1}', '${pages.length}']),
              help: SetupStrings.finishHint.tr(),
              // The first step welcomes with the terrain, which plays by itself (FR-040); the
              // other steps keep their room for the form.
              hero: !review && at == 0
                  ? const HairlineHero(kind: HairlineFigureKind.terrain, width: 180)
                  : null,
              primaryAction: !review && s.dismissed
                  ? AppButton(
                      key: const ValueKey<String>('setup_remind'),
                      label: SetupStrings.remindAgain.tr(),
                      variant: AppButtonVariant.secondary,
                      onPressed: () => unawaited(context.read<SetupCubit>().reopen()),
                    )
                  : null,
            ),
            SetupStepper(pages: pages, current: page, status: s, onTap: _goTo),
            const SizedBox(height: AppSizes.s12),
            Expanded(
              child: _RulesToasts(
                child: SingleChildScrollView(
                  key: ValueKey<String>('setup_scroll_${page.wire}'),
                  padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s16),
                  child: Align(
                    alignment: AlignmentDirectional.topStart,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: AppSizes.formMax + 160),
                      child: SetupPageFrame(
                        key: ValueKey<String>('setup_page_body_${page.wire}'),
                        page: page,
                        status: s,
                        missing: s.missing(pages).length,
                        onChangeKind: pages.contains(SetupPage.identity)
                            ? () => _goTo(SetupPage.identity)
                            : null,
                        child: SetupPageBody(
                          page: page,
                          status: s,
                          access: widget.access,
                          onGoTo: _goTo,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (!review)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: AppSizes.formMax + 160),
                  child: SetupFooter(
                    first: at == 0,
                    last: at == pages.length - 1,
                    hint: hint?.$1.tr(args: hint.$2),
                    onBack: () => _goTo(pages[at - 1]),
                    onNext: () => _next(s, pages, page),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Says "Saved" or what went wrong when a clinic rule is saved from a page of the guide.
class _RulesToasts extends StatelessWidget {
  const _RulesToasts({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (context.read<ClinicRulesCubit?>() == null) {
      return child;
    }
    return BlocListener<ClinicRulesCubit, ClinicRulesState>(
      listenWhen: (ClinicRulesState a, ClinicRulesState b) =>
          a.saved != b.saved || (b.failure != null && a.failure != b.failure),
      listener: (BuildContext context, ClinicRulesState s) {
        if (s.failure != null) {
          AppToast.show(context, message: s.failure!.messageKey.tr(), tone: AppTone.danger);
        } else {
          AppToast.show(context, message: SettingsStrings.regionSaved.tr(), tone: AppTone.success);
        }
      },
      child: child,
    );
  }
}
