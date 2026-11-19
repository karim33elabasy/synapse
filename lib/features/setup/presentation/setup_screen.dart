import 'dart:async';

import 'package:dartz/dartz.dart' show Either, Unit;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/settings_strings.dart';
import 'package:synapse/core/strings/setup_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/billing/presentation/method_label.dart';
import 'package:synapse/features/booking/presentation/booking_factory.dart';
import 'package:synapse/features/settings/presentation/manager/clinic_rules_cubit.dart';
import 'package:synapse/features/settings/presentation/manager/money_settings_cubit.dart';
import 'package:synapse/features/settings/presentation/widgets/clinic_rules_sections.dart';
import 'package:synapse/features/settings/presentation/widgets/settings_back_button.dart';
import 'package:synapse/features/setup/domain/setup_status.dart';
import 'package:synapse/features/setup/domain/setup_usecases.dart';
import 'package:synapse/features/setup/presentation/setup_texts.dart';
import 'package:synapse/features/setup/presentation/setup_work_page.dart';

class SetupCubit extends StreamCubit<SetupStatus> {
  SetupCubit({
    required this.watchUsecase,
    required this.dismissUsecase,
    required this.setPageUsecase,
    required this.confirmUsecase,
  });

  final WatchSetupStatusUsecase watchUsecase;
  final SetSetupDismissedUsecase dismissUsecase;
  final SetSetupPageUsecase setPageUsecase;
  final ConfirmSetupStepUsecase confirmUsecase;

  void watch() => listenTo(watchUsecase(params: const NoParams()));

  Future<Either<Failure, Unit>> dismiss() => dismissUsecase(params: true);

  Future<Either<Failure, Unit>> reopen() => dismissUsecase(params: false);

  /// The guide opens on [page] next time.
  Future<Either<Failure, Unit>> remember(SetupPage page) => setPageUsecase(params: page);

  /// The owner kept the recommended setting of [step].
  Future<Either<Failure, Unit>> confirm(SetupStep step) => confirmUsecase(params: step);
}

/// The setup guide (first run): a short list of pages, one plain question each, walked with Back and
/// Next. Pages with a recommended setting are finished by pressing Next; the others open the right
/// screen and the bar above every screen brings the owner back. It opens where the owner left off.
class SetupScreen extends StatefulWidget {
  const SetupScreen({this.access = const SetupAccess(), super.key});

  /// What the member may set up: pages they may not change are left out.
  final SetupAccess access;

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  SetupPage? _page;

  void _goTo(SetupPage page) {
    setState(() => _page = page);
    unawaited(context.read<SetupCubit>().remember(page));
  }

  /// Next: a page that starts with its recommended setting is accepted as it is.
  void _next(SetupStatus s, List<SetupPage> pages, SetupPage page) {
    final SetupCubit cubit = context.read<SetupCubit>();
    for (final SetupStep step in page.steps) {
      if (step.hasDefault && !s.isDone(step)) {
        unawaited(cubit.confirm(step));
      }
    }
    final int at = pages.indexOf(page);
    if (at + 1 < pages.length) {
      _goTo(pages[at + 1]);
    }
  }

  /// Opens the screen where this page is filled in. The page is remembered first, so "Continue
  /// setup" on the bar above that screen comes back here (or to the next page once this one is done).
  void _open(SetupPage page, String route) {
    unawaited(context.read<SetupCubit>().remember(page));
    context.go(route);
  }

  Future<void> _finish() async {
    final GoRouter router = GoRouter.of(context);
    await context.read<SetupCubit>().dismiss();
    router.go(AppRoutes.root);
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
        // The first status decides where the guide opens: where the owner left off.
        SetupPage page = _page ??= s.resume(pages);
        if (!pages.contains(page)) {
          page = _page = pages.first;
        }
        final int at = pages.indexOf(page);
        final SetupPageTexts texts = SetupPageTexts.of(page);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AppPageHeader(
              leading: const SettingsBackButton(),
              title: SetupStrings.title.tr(),
              subtitle: SetupStrings.wizStepOf.tr(args: <String>['${at + 1}', '${pages.length}']),
              help: SetupStrings.finishHint.tr(),
              // After "I finished the setup" the bar is gone; it can be brought back from here.
              primaryAction: s.dismissed
                  ? AppButton(
                      key: const ValueKey<String>('setup_remind'),
                      label: SetupStrings.remindAgain.tr(),
                      variant: AppButtonVariant.secondary,
                      onPressed: () => unawaited(context.read<SetupCubit>().reopen()),
                    )
                  : null,
            ),
            _Stepper(pages: pages, current: page, status: s, onTap: _goTo),
            const SizedBox(height: AppSizes.s12),
            Expanded(
              child: _RulesToasts(
                child: SingleChildScrollView(
                  key: ValueKey<String>('setup_scroll_${page.name}'),
                  padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s16),
                  child: Align(
                    alignment: AlignmentDirectional.topStart,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: AppSizes.formMax + 160),
                      child: _PageFrame(
                        key: ValueKey<String>('setup_page_body_${page.name}'),
                        page: page,
                        texts: texts,
                        status: s,
                        missing: s.missing(pages).length,
                        child: _body(context, s, pages, page),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // As wide as the page card above it: Back under the card's start edge, Next under
            // its end edge (not stranded at the far side of a wide window).
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: AppSizes.formMax + 160),
                child: _Footer(
                  page: page,
                  status: s,
                  first: at == 0,
                  onBack: () => _goTo(pages[at - 1]),
                  onNext: () => _next(s, pages, page),
                  onFinish: () => unawaited(_finish()),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _body(BuildContext context, SetupStatus s, List<SetupPage> pages, SetupPage page) {
    switch (page) {
      case SetupPage.basics:
        return const _BasicsBody();
      case SetupPage.specialties:
        return _OpenBody(
          lines: <_Line>[
            _Line(
              done: s.services > 0,
              text: s.services > 0
                  ? SetupStrings.specCount.tr(args: <String>['${s.services}'])
                  : SetupStrings.specNone.tr(),
            ),
          ],
          buttonKey: 'setup_open_specialties',
          buttonLabel: SetupStrings.specOpen.tr(),
          primary: !s.isPageDone(page),
          onOpen: () => _open(page, AppRoutes.catalog),
        );
      case SetupPage.doctors:
        return _OpenBody(
          lines: <_Line>[
            _Line(
              done: s.doctors > 0,
              text: s.doctors > 0
                  ? SetupStrings.docCount.tr(args: <String>['${s.doctors}'])
                  : SetupStrings.docNone.tr(),
            ),
            if (s.doctors > 0)
              _Line(
                done: s.doctorsWithoutHours == 0,
                text: s.doctorsWithoutHours == 0
                    ? SetupStrings.docHoursDone.tr()
                    : SetupStrings.docHoursMissing.tr(args: <String>['${s.doctorsWithoutHours}']),
              ),
          ],
          buttonKey: 'setup_open_doctors',
          buttonLabel: SetupStrings.docOpen.tr(),
          primary: !s.isPageDone(page),
          onOpen: () => _open(page, AppRoutes.doctors),
        );
      case SetupPage.prices:
        return _OpenBody(
          lines: <_Line>[
            _Line(
              done: s.isPageDone(page),
              text: s.services == 0
                  ? SetupStrings.priceNoServices.tr()
                  : s.unpriced == 0
                  ? SetupStrings.priceDone.tr()
                  : SetupStrings.priceMissing.tr(args: <String>['${s.unpriced}']),
            ),
          ],
          buttonKey: 'setup_open_prices',
          buttonLabel: SetupStrings.priceOpen.tr(),
          primary: !s.isPageDone(page),
          onOpen: s.services == 0 ? null : () => _open(page, AppRoutes.priceEntry),
        );
      case SetupPage.work:
        return SetupWorkPage(access: widget.access);
      case SetupPage.money:
        return _MoneyBody(onOpen: () => _open(page, AppRoutes.moneySettings));
      case SetupPage.staff:
        return _OpenBody(
          lines: <_Line>[
            _Line(
              done: s.staff > 1,
              text: s.staff > 1
                  ? SetupStrings.staffCount.tr(args: <String>['${s.staff}'])
                  : SetupStrings.staffOnlyYou.tr(),
            ),
          ],
          buttonKey: 'setup_open_staff',
          buttonLabel: SetupStrings.staffOpen.tr(),
          primary: false,
          onOpen: () => _open(page, AppRoutes.staff),
        );
      case SetupPage.finish:
        return _FinishBody(status: s, pages: pages, canBook: widget.access.book, onGoTo: _goTo);
    }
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

/// The numbered pages across the top: where the owner is, and which pages are done. A tap jumps.
class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.pages,
    required this.current,
    required this.status,
    required this.onTap,
  });

  final List<SetupPage> pages;
  final SetupPage current;
  final SetupStatus status;
  final ValueChanged<SetupPage> onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final int at = pages.indexOf(current);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        ClipRRect(
          borderRadius: BorderRadius.circular(AppSizes.r6),
          child: SizedBox(
            height: AppSizes.s8,
            child: Row(
              children: <Widget>[
                Expanded(
                  flex: at + 1,
                  child: ColoredBox(color: c.primary),
                ),
                Expanded(
                  flex: pages.length - at - 1,
                  child: ColoredBox(color: c.surfaceSunken),
                ),
              ],
            ),
          ),
        ),
        Wrap(
          spacing: AppSizes.s8,
          runSpacing: AppSizes.s8,
          children: <Widget>[
            for (int i = 0; i < pages.length; i++)
              _StepChip(
                number: i + 1,
                page: pages[i],
                selected: pages[i] == current,
                done: pages[i] != SetupPage.finish && status.isPageDone(pages[i]),
                onTap: () => onTap(pages[i]),
              ),
          ],
        ),
      ],
    );
  }
}

class _StepChip extends StatelessWidget {
  const _StepChip({
    required this.number,
    required this.page,
    required this.selected,
    required this.done,
    required this.onTap,
  });

  final int number;
  final SetupPage page;
  final bool selected;
  final bool done;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final String name = SetupPageTexts.of(page).name.tr();
    return AppChip(
      // The key tells a finished page from an open one (and lets a test see the tick).
      key: ValueKey<String>('setup_step_${page.name}${done ? '_done' : ''}'),
      label: '$number. $name',
      icon: done ? AppIcons.check : null,
      selected: selected,
      onPressed: onTap,
    );
  }
}

/// One page: its question, why it matters, the info icon, its state, then the page's own content.
class _PageFrame extends StatelessWidget {
  const _PageFrame({
    required this.page,
    required this.texts,
    required this.status,
    required this.missing,
    required this.child,
    super.key,
  });

  final SetupPage page;
  final SetupPageTexts texts;
  final SetupStatus status;
  final int missing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final bool finish = page == SetupPage.finish;
    final bool done = status.isPageDone(page);
    final bool optional = page.steps.every((SetupStep s) => s.optional);
    final String question = finish
        ? (missing == 0 ? SetupStrings.finishReady : SetupStrings.finishAlmost).tr()
        : texts.question.tr();
    return AppCard(
      padding: const EdgeInsets.all(AppSizes.s24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s12,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSizes.s12,
            children: <Widget>[
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: AppInfoLabel(
                    label: question,
                    help: texts.info?.tr(),
                    helpTitle: texts.name.tr(),
                    style: context.type.title.copyWith(color: c.textPrimary),
                  ),
                ),
              ),
              if (!finish)
                AppStatusChip(
                  key: ValueKey<String>('setup_state_${page.name}'),
                  label:
                      (done
                              ? SetupStrings.done
                              : optional
                              ? SetupStrings.wizOptionalTag
                              : SetupStrings.toDo)
                          .tr(),
                  tone: done ? AppTone.success : AppTone.neutral,
                  icon: done ? AppIcons.check : null,
                ),
            ],
          ),
          if (texts.why != null)
            Text(
              SetupStrings.wizWhy.tr(args: <String>[texts.why!.tr()]),
              style: context.type.body.copyWith(color: c.textSecondary),
            ),
          if (finish)
            Text(
              missing == 0
                  ? SetupStrings.allDone.tr()
                  : SetupStrings.finishMissing.tr(args: <String>['$missing']),
              style: context.type.body.copyWith(color: c.textSecondary),
            ),
          if (page.hasDefault && !done)
            Container(
              key: const ValueKey<String>('setup_recommended'),
              padding: const EdgeInsets.all(AppSizes.s12),
              decoration: BoxDecoration(
                color: c.primarySoft,
                borderRadius: BorderRadius.circular(AppSizes.r8),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSizes.s8,
                children: <Widget>[
                  Icon(AppIcons.checkCircle, size: AppSizes.iconDesktop, color: c.primary),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          SetupStrings.wizUseRecommended.tr(),
                          style: context.type.bodyStrong.copyWith(color: c.textPrimary),
                        ),
                        Text(
                          SetupStrings.wizRecommendedHint.tr(),
                          style: context.type.body.copyWith(color: c.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          child,
        ],
      ),
    );
  }
}

/// Back on the start side; Next (or "I finished the setup" on the last page) on the end side.
class _Footer extends StatelessWidget {
  const _Footer({
    required this.page,
    required this.status,
    required this.first,
    required this.onBack,
    required this.onNext,
    required this.onFinish,
  });

  final SetupPage page;
  final SetupStatus status;
  final bool first;
  final VoidCallback onBack;
  final VoidCallback onNext;
  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final bool finish = page == SetupPage.finish;
    final bool done = status.isPageDone(page);
    final String? hint = finish
        ? (status.dismissed ? SetupStrings.finishedNote : null)
        : (done || page.hasDefault ? null : SetupStrings.wizSkipHint);
    return Container(
      padding: const EdgeInsetsDirectional.only(top: AppSizes.s12),
      decoration: BoxDecoration(
        border: BorderDirectional(top: BorderSide(color: c.border)),
      ),
      child: Row(
        spacing: AppSizes.s12,
        children: <Widget>[
          if (!first)
            AppButton(
              key: const ValueKey<String>('setup_back'),
              label: SetupStrings.wizBack.tr(),
              variant: AppButtonVariant.secondary,
              icon: AppIcons.back(context),
              onPressed: onBack,
            ),
          Expanded(
            child: hint == null
                ? const SizedBox.shrink()
                : Text(
                    hint.tr(),
                    textAlign: TextAlign.end,
                    style: context.type.caption.copyWith(color: c.textMuted),
                  ),
          ),
          if (finish)
            AppButton(
              key: const ValueKey<String>('setup_finish'),
              label: SetupStrings.finish.tr(),
              icon: AppIcons.check,
              onPressed: status.dismissed ? null : onFinish,
            )
          else
            AppButton(
              key: const ValueKey<String>('setup_next'),
              label: SetupStrings.wizNext.tr(),
              icon: AppIcons.next(context),
              onPressed: onNext,
            ),
        ],
      ),
    );
  }
}

class _Line {
  const _Line({required this.done, required this.text});

  final bool done;
  final String text;
}

/// A page that is filled in on another screen: what is there now, and one button that opens it.
class _OpenBody extends StatelessWidget {
  const _OpenBody({
    required this.lines,
    required this.buttonKey,
    required this.buttonLabel,
    required this.primary,
    required this.onOpen,
  });

  final List<_Line> lines;
  final String buttonKey;
  final String buttonLabel;

  /// The filled button while the page still needs the owner; an outline once it is done.
  final bool primary;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSizes.s12,
      children: <Widget>[
        for (final _Line l in lines) _StateLine(done: l.done, text: l.text),
        AppButton(
          key: ValueKey<String>(buttonKey),
          label: buttonLabel,
          variant: primary ? AppButtonVariant.soft : AppButtonVariant.secondary,
          onPressed: onOpen,
        ),
        Text(
          SetupStrings.wizOpensScreen.tr(),
          style: context.type.caption.copyWith(color: c.textMuted),
        ),
      ],
    );
  }
}

class _StateLine extends StatelessWidget {
  const _StateLine({required this.done, required this.text});

  final bool done;
  final String text;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Row(
      spacing: AppSizes.s8,
      children: <Widget>[
        Icon(
          done ? AppIcons.checkCircle : AppIcons.info,
          size: AppSizes.iconDesktop,
          color: done ? c.success : c.textMuted,
        ),
        Expanded(
          child: Text(text, style: context.type.body.copyWith(color: c.textPrimary)),
        ),
      ],
    );
  }
}

/// Page 1: the same Region and calendar form as Settings → Clinic, already filled for the country.
class _BasicsBody extends StatelessWidget {
  const _BasicsBody();

  @override
  Widget build(BuildContext context) {
    if (context.read<ClinicRulesCubit?>() == null) {
      return const SizedBox.shrink();
    }
    return BlocBuilder<ClinicRulesCubit, ClinicRulesState>(
      builder: (BuildContext context, ClinicRulesState s) {
        final rules = s.rules;
        if (rules == null) {
          return const AppSkeleton(rows: 3);
        }
        return ClinicRegionSection(
          // Keyed by the saved values, so the form follows a save (or a change from another PC).
          key: ValueKey<String>(
            'setup_region_${rules.country}_${rules.timezone}_${rules.weekStart}_${rules.use24h}_${rules.currency}',
          ),
          rules: rules,
          busy: s.busy,
        );
      },
    );
  }
}

/// Page 6: what a new clinic already has for payments and the cash drawer, and the way to change it.
class _MoneyBody extends StatelessWidget {
  const _MoneyBody({required this.onOpen});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final Widget open = _OpenBody(
      lines: const <_Line>[],
      buttonKey: 'setup_open_money',
      buttonLabel: SetupStrings.moneyOpen.tr(),
      primary: false,
      onOpen: onOpen,
    );
    if (context.read<MoneySettingsCubit?>() == null) {
      return open;
    }
    final String lang = context.locale.languageCode;
    return BlocBuilder<MoneySettingsCubit, MoneySettingsState>(
      builder: (BuildContext context, MoneySettingsState s) {
        final List<String> names = <String>[
          for (final PaymentMethodEntity m in s.methods)
            if (m.isActive) methodLabel(m, lang),
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSizes.s12,
          children: <Widget>[
            _StateLine(
              done: names.isNotEmpty,
              text: names.isEmpty
                  ? SetupStrings.moneyNoMethods.tr()
                  : SetupStrings.moneyMethods.tr(args: <String>[names.join(' · ')]),
            ),
            _StateLine(
              done: true,
              text:
                  (s.cash.requireOpenDay
                          ? SetupStrings.moneyDayRequired
                          : SetupStrings.moneyDayAuto)
                      .tr(),
            ),
            open,
          ],
        );
      },
    );
  }
}

/// The last page: what is done and what is missing, then what to do next.
class _FinishBody extends StatelessWidget {
  const _FinishBody({
    required this.status,
    required this.pages,
    required this.canBook,
    required this.onGoTo,
  });

  final SetupStatus status;
  final List<SetupPage> pages;
  final bool canBook;
  final ValueChanged<SetupPage> onGoTo;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final bool booked = status.isDone(SetupStep.firstBooking);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s12,
      children: <Widget>[
        Text(
          SetupStrings.finishSummary.tr(),
          style: context.type.subtitle.copyWith(color: c.textPrimary),
        ),
        for (final SetupPage p in pages)
          if (p != SetupPage.finish) _SummaryRow(page: p, status: status, onGoTo: () => onGoTo(p)),
        const SizedBox(height: AppSizes.s4),
        Text(
          SetupStrings.finishNextTitle.tr(),
          style: context.type.subtitle.copyWith(color: c.textPrimary),
        ),
        _NextCard(
          title: SetupStrings.finishDesk.tr(),
          body: SetupStrings.finishDeskBody.tr(),
          buttonKey: 'setup_open_desk',
          onPressed: () => context.go(AppRoutes.desk),
        ),
        if (canBook)
          _NextCard(
            title: SetupStrings.finishBook.tr(),
            body: (booked ? SetupStrings.finishBookDone : SetupStrings.finishBookBody).tr(),
            buttonKey: 'setup_open_firstBooking',
            done: booked,
            onPressed: () => unawaited(openBookSheet(context)),
          ),
      ],
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.page, required this.status, required this.onGoTo});

  final SetupPage page;
  final SetupStatus status;
  final VoidCallback onGoTo;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final bool done = status.isPageDone(page);
    final bool optional = page.steps.every((SetupStep s) => s.optional);
    return Row(
      key: ValueKey<String>('setup_summary_${page.name}'),
      spacing: AppSizes.s12,
      children: <Widget>[
        Icon(
          done ? AppIcons.checkCircle : (optional ? AppIcons.info : AppIcons.warning),
          size: AppSizes.iconDesktop,
          color: done ? c.success : (optional ? c.textMuted : c.warning),
        ),
        Expanded(
          child: Text(
            SetupPageTexts.of(page).name.tr(),
            style: context.type.body.copyWith(color: c.textPrimary),
          ),
        ),
        AppStatusChip(
          label:
              (done
                      ? SetupStrings.done
                      : optional
                      ? SetupStrings.wizOptionalTag
                      : SetupStrings.wizMissingTag)
                  .tr(),
          tone: done ? AppTone.success : (optional ? AppTone.neutral : AppTone.warning),
        ),
        AppButton(
          key: ValueKey<String>('setup_fix_${page.name}'),
          label: (done ? SetupStrings.finishChange : SetupStrings.finishComplete).tr(),
          variant: done || optional ? AppButtonVariant.ghost : AppButtonVariant.soft,
          onPressed: onGoTo,
        ),
      ],
    );
  }
}

class _NextCard extends StatelessWidget {
  const _NextCard({
    required this.title,
    required this.body,
    required this.buttonKey,
    required this.onPressed,
    this.done = false,
  });

  final String title;
  final String body;
  final String buttonKey;
  final VoidCallback onPressed;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Container(
      padding: const EdgeInsets.all(AppSizes.s12),
      decoration: BoxDecoration(
        color: c.surfaceSunken,
        borderRadius: BorderRadius.circular(AppSizes.r8),
      ),
      child: Row(
        spacing: AppSizes.s12,
        children: <Widget>[
          if (done) Icon(AppIcons.checkCircle, size: AppSizes.iconDesktop, color: c.success),
          Expanded(
            child: Text(body, style: context.type.body.copyWith(color: c.textSecondary)),
          ),
          AppButton(
            key: ValueKey<String>(buttonKey),
            label: title,
            variant: AppButtonVariant.secondary,
            onPressed: onPressed,
          ),
        ],
      ),
    );
  }
}
