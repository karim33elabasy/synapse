import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/signed_in_member_entity.dart';
import 'package:synapse/core/auth/manager/session_bloc.dart';
import 'package:synapse/core/auth/role_names.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/auth_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_lock_screen.dart';
import 'package:synapse/core/widgets/app_person_tile.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/features/sign_in/presentation/manager/lock_cubit.dart';
import 'package:synapse/features/sign_in/presentation/manager/team_enter_cubit.dart';
import 'package:synapse/features/sign_in/presentation/widgets/clinic_brand.dart';
import 'package:synapse/features/sign_in/presentation/widgets/credentials_form.dart';
import 'package:synapse/features/sign_in/presentation/widgets/language_switch_button.dart';
import 'package:synapse/features/sign_in/presentation/widgets/password_setup.dart';
import 'package:synapse/features/sign_in/presentation/widgets/pin_entry.dart';
import 'package:synapse/features/sign_in/presentation/widgets/pin_setup.dart';
import 'package:synapse/features/sign_in/presentation/widgets/team_enter_dialog.dart';

/// The lock screen: people signed in on this PC, PIN entry, "Sign in", choosing a PIN and a
/// new password. Shown above the whole app while nobody is working; the screen underneath
/// (and what was typed in it) stays exactly as it was.
class LockOverlay extends StatelessWidget {
  const LockOverlay({super.key});

  @override
  Widget build(BuildContext context) {
    final SessionState session = context.watch<SessionBloc>().state;
    if (session is SessionStarting) {
      // Before the first answer: an empty opaque screen, nothing from the app shows.
      return Material(color: context.colors.canvas, child: const SizedBox.expand());
    }
    final List<SignedInMemberEntity> people = session is SessionLocked
        ? session.members
        : const <SignedInMemberEntity>[];
    final String? preselected = session is SessionLocked ? session.lastMemberId : null;
    return BlocBuilder<LockCubit, LockScreenState>(
      builder: (BuildContext context, LockScreenState state) {
        final LockCubit cubit = context.read<LockCubit>();
        // Esc goes back one step (to the list of people, also with one person signed in).
        return CallbackShortcuts(
          bindings: <ShortcutActivator, VoidCallback>{
            const SingleActivator(LogicalKeyboardKey.escape): () => cubit.back(people),
          },
          child: FocusScope(
            autofocus: true,
            child: _screen(context, state, cubit, people, preselected),
          ),
        );
      },
    );
  }

  /// Asks first, then removes [p] from this PC's quick sign-in.
  static Future<void> _remove(BuildContext context, LockCubit cubit, SignedInMemberEntity p) async {
    final bool ok = await showAppConfirm(
      context,
      title: AuthStrings.lockRemoveTitle.tr(args: <String>[p.displayName]),
      body: AuthStrings.lockRemoveBody.tr(),
      confirmLabel: AuthStrings.lockRemoveConfirm.tr(),
      cancelLabel: CommonStrings.cancel.tr(),
      danger: true,
    );
    if (ok) {
      await cubit.removePerson(p.memberId);
    }
  }

  /// Why a person could not be removed (their work has not reached the clinic yet, or another reason).
  static Widget _removeRefused(BuildContext context, Failure failure) {
    final AppColors c = context.colors;
    return AppBanner(
      key: const ValueKey<String>('lock_remove_refused'),
      message: failure is WaitingChangesFailure
          ? trCounted(failure.messageKey, <String>['${failure.count}'])
          : failure.messageKey.tr(),
      icon: AppIcons.info,
      fg: c.info,
      bg: c.infoSoft,
    );
  }

  Widget _screen(
    BuildContext context,
    LockScreenState state,
    LockCubit cubit,
    List<SignedInMemberEntity> people,
    String? preselected,
  ) {
    final String heading = state.clinicName.isEmpty ? BrandConstants.productName : state.clinicName;
    final LockBrand brand = state.clinicName.isEmpty
        ? const ProductBrand()
        : clinicLockBrand(context, state.clinicName);
    final SignedInMemberEntity? person = people
        .where((SignedInMemberEntity p) => p.memberId == state.memberId)
        .firstOrNull;
    Widget frame({required String title, String? intro, Widget? leading, required Widget child}) =>
        AppLockScreen(
          heading: heading,
          brand: brand,
          title: title,
          intro: intro,
          leading: leading,
          topEnd: const LanguageSwitchButton(),
          child: child,
        );
    // The quiet "Synapse team" entry (specs/016 US7): its session is kept in memory only, so
    // nobody is added to the list above.
    final TeamEnterCubit Function()? team = context.read<LockCubitFactory?>()?.createTeamEnter;
    Widget teamLink() => team == null
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsetsDirectional.only(top: AppSizes.s16),
            child: Center(
              child: AppButton(
                key: const ValueKey<String>('lock_team'),
                label: AuthStrings.teamName.tr(),
                variant: AppButtonVariant.ghost,
                onPressed: state.busy
                    ? null
                    : () async {
                        final CurrentMember? m = await showTeamEnterDialog(context, create: team);
                        if (m != null && context.mounted) {
                          context.read<SessionBloc>().add(Unlocked(m));
                        }
                      },
              ),
            ),
          );
    Widget back() => people.isEmpty && state.step != LockStep.choosePin
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsetsDirectional.only(top: AppSizes.s8),
            child: AppButton(
              key: const ValueKey<String>('lock_back'),
              label: CommonStrings.back.tr(),
              icon: AppIcons.back(context),
              variant: AppButtonVariant.ghost,
              expand: true,
              onPressed: state.busy ? null : () => cubit.back(people),
            ),
          );

    switch (state.step) {
      case LockStep.people:
        if (people.isEmpty) {
          // Nobody is signed in on a registered PC: only "Sign in".
          return frame(
            title: AuthStrings.signIn.tr(),
            intro: AuthStrings.lockSignInIntro.tr(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                CredentialsForm(
                  busy: state.busy,
                  failure: state.failure,
                  onSubmit: (String n, String p) => cubit.signIn(signInName: n, password: p),
                ),
                teamLink(),
              ],
            ),
          );
        }
        return frame(
          title: AuthStrings.lockTitle.tr(),
          intro: AuthStrings.lockIntro.tr(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (final SignedInMemberEntity p in people) ...<Widget>[
                AppPersonTile(
                  key: ValueKey<String>('person_${p.memberId}'),
                  name: p.displayName,
                  roleLabel: roleKeyLabel(p.roleKey),
                  blockedLabel: p.pinBlocked || p.sessionEnded
                      ? AuthStrings.lockSignInAgain.tr()
                      : null,
                  autofocus: p.memberId == preselected,
                  onPressed: () => cubit.choose(p),
                  onRemove: cubit.signOutUsecase == null || state.busy
                      ? null
                      : () => _remove(context, cubit, p),
                  removeTooltip: AuthStrings.lockRemoveTooltip.tr(),
                ),
                const SizedBox(height: AppSizes.s8),
              ],
              if (state.failure != null) ...<Widget>[
                _removeRefused(context, state.failure!),
                const SizedBox(height: AppSizes.s8),
              ],
              const SizedBox(height: AppSizes.s8),
              AppButton(
                key: const ValueKey<String>('lock_sign_in_new'),
                label: AuthStrings.lockSignInNew.tr(),
                variant: AppButtonVariant.secondary,
                onPressed: cubit.showSignIn,
              ),
              teamLink(),
            ],
          ),
        );
      case LockStep.pin:
        return frame(
          title: person?.displayName ?? AuthStrings.lockTitle.tr(),
          leading: person == null ? null : AppAvatar(name: person.displayName, size: AppSizes.s64),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              PinEntry(
                hint: AuthStrings.lockPinIntro.tr(),
                busy: state.busy,
                attempt: state.attempt,
                failure: state.failure,
                onSubmit: cubit.submitPin,
              ),
              const SizedBox(height: AppSizes.s8),
              AppButton(
                key: const ValueKey<String>('lock_forgot'),
                label: AuthStrings.lockForgot.tr(),
                variant: AppButtonVariant.ghost,
                expand: true,
                onPressed: cubit.toggleForgot,
              ),
              if (state.forgot) ...<Widget>[
                const SizedBox(height: AppSizes.s8),
                AppBanner(
                  message: AuthStrings.lockForgotBody.tr(),
                  icon: AppIcons.info,
                  fg: context.colors.info,
                  bg: context.colors.infoSoft,
                ),
                const SizedBox(height: AppSizes.s8),
                AppButton(
                  key: const ValueKey<String>('lock_forgot_sign_in'),
                  label: AuthStrings.signIn.tr(),
                  variant: AppButtonVariant.secondary,
                  expand: true,
                  onPressed: cubit.showSignIn,
                ),
              ],
              // With one person the list is skipped, so their removal is offered here.
              if (people.length == 1 && person != null && cubit.signOutUsecase != null) ...<Widget>[
                const SizedBox(height: AppSizes.s8),
                AppButton(
                  key: const ValueKey<String>('lock_remove_me'),
                  label: AuthStrings.lockRemoveMe.tr(args: <String>[person.displayName]),
                  variant: AppButtonVariant.ghost,
                  expand: true,
                  onPressed: state.busy ? null : () => _remove(context, cubit, person),
                ),
                if (state.failure is WaitingChangesFailure) ...<Widget>[
                  const SizedBox(height: AppSizes.s8),
                  _removeRefused(context, state.failure!),
                ],
              ],
              back(),
            ],
          ),
        );
      case LockStep.signIn:
        final bool ended = state.failure is SessionEndedFailure;
        final bool blocked = state.failure is PinBlockedFailure || ended;
        return frame(
          title: AuthStrings.signIn.tr(),
          intro: ended
              ? AuthStrings.lockSessionEndedBody.tr()
              : (blocked ? AuthStrings.lockBlockedBody.tr() : AuthStrings.lockSignInIntro.tr()),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              CredentialsForm(
                busy: state.busy,
                failure: blocked ? null : state.failure,
                onSubmit: (String n, String p) => cubit.signIn(signInName: n, password: p),
              ),
              back(),
              teamLink(),
            ],
          ),
        );
      case LockStep.choosePin:
        return frame(
          title: AuthStrings.pinChooseTitle.tr(),
          intro: person != null && !person.hasPin ? AuthStrings.lockNoPinBody.tr() : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              PinSetup(
                length: state.pinLength,
                busy: state.busy,
                failure: state.failure,
                onSave: (String pin, String confirm) => cubit.savePin(pin: pin, confirm: confirm),
              ),
              back(),
            ],
          ),
        );
      case LockStep.changePassword:
        return frame(
          title: AuthStrings.passwordChangeTitle.tr(),
          intro: AuthStrings.passwordChangeIntro.tr(),
          child: PasswordSetup(
            busy: state.busy,
            failure: state.failure,
            onSave: (String p, String c) => cubit.changePassword(newPassword: p, confirm: c),
          ),
        );
    }
  }
}
