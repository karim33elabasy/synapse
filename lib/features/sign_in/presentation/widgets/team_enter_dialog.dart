import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/team_clinic.dart';
import 'package:synapse/core/auth/domain/failures/team_failures.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/auth_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_password_field.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/sign_in/presentation/manager/team_enter_cubit.dart';

/// Opens the "Synapse team" dialog (specs/016 US7). Returns the member who entered, or null when
/// the dialog was closed. Nothing typed here is kept once it closes.
Future<CurrentMember?> showTeamEnterDialog(
  BuildContext context, {
  required TeamEnterCubit Function() create,
}) {
  return showAppDialog<CurrentMember>(
    context,
    builder: (BuildContext _) =>
        BlocProvider<TeamEnterCubit>(create: (_) => create(), child: const TeamEnterDialog()),
  );
}

/// E-mail and passcode, then the clinic to enter (searchable). Errors in plain words.
class TeamEnterDialog extends StatefulWidget {
  const TeamEnterDialog({super.key});

  @override
  State<TeamEnterDialog> createState() => _TeamEnterDialogState();
}

class _TeamEnterDialogState extends State<TeamEnterDialog> {
  final TextEditingController _email = TextEditingController();
  final TextEditingController _passcode = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _passcode.dispose();
    super.dispose();
  }

  TeamCredentials get _credentials => TeamCredentials(email: _email.text, passcode: _passcode.text);

  void _next(TeamEnterCubit cubit) {
    if (_credentials.complete) {
      cubit.showClinics(_credentials);
    }
  }

  Future<void> _enter(TeamEnterCubit cubit, TeamClinic clinic) async {
    final CurrentMember? member = await cubit.enter(clinic);
    if (member != null && mounted) {
      _passcode.clear();
      Navigator.of(context).pop(member);
    }
  }

  /// The failure in plain words, with what it needs filled in (tries left, the time to try again).
  String _message(BuildContext context, Failure f) {
    if (f is TeamWrongPasscodeFailure && f.left != null) {
      return f.messageKey.tr(args: <String>['${f.left}']);
    }
    if (f is TeamLockedFailure && f.until != null) {
      final String lang = context.locale.languageCode;
      return f.messageKey.tr(args: <String>[AppFormat.time(f.until!, lang)]);
    }
    if (f is TeamOtherClinicFailure) {
      return f.messageKey.tr(args: <String>[f.pcClinicName]);
    }
    if (f is NeedsInternetFailure) {
      return AuthStrings.teamOffline.tr();
    }
    return f.messageKey.tr();
  }

  Widget _failure(BuildContext context, Failure f) {
    final AppColors c = context.colors;
    final bool calm = f is NeedsInternetFailure;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSizes.s12),
      child: AppBanner(
        key: const ValueKey<String>('team_failure'),
        message: _message(context, f),
        icon: calm ? AppIcons.info : AppIcons.warning,
        fg: calm ? c.info : c.warning,
        bg: calm ? c.infoSoft : c.warningSoft,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<TeamEnterCubit, TeamEnterState>(
      builder: (BuildContext context, TeamEnterState s) {
        final TeamEnterCubit cubit = context.read<TeamEnterCubit>();
        return s.step == TeamEnterStep.credentials
            ? _credentialsStep(context, s, cubit)
            : _clinicsStep(context, s, cubit);
      },
    );
  }

  Widget _credentialsStep(BuildContext context, TeamEnterState s, TeamEnterCubit cubit) {
    final bool ready = _credentials.complete;
    return AppDialog(
      title: AuthStrings.teamName.tr(),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(AuthStrings.teamIntro.tr()),
          const SizedBox(height: AppSizes.s16),
          if (s.failure != null) _failure(context, s.failure!),
          AppTextField(
            key: const ValueKey<String>('team_email'),
            controller: _email,
            label: AuthStrings.teamEmail.tr(),
            autofocus: true,
            ltr: true,
            enabled: !s.busy,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: AppSizes.s12),
          AppPasswordField(
            key: const ValueKey<String>('team_passcode'),
            controller: _passcode,
            label: AuthStrings.teamPasscode.tr(),
            showLabel: AuthStrings.fieldsShowPassword.tr(),
            hideLabel: AuthStrings.fieldsHidePassword.tr(),
            enabled: !s.busy,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _next(cubit),
          ),
        ],
      ),
      actions: <Widget>[
        AppButton(
          key: const ValueKey<String>('team_cancel'),
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: s.busy ? null : () => Navigator.of(context).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('team_continue'),
          label: AuthStrings.teamContinue.tr(),
          isLoading: s.busy,
          disabledReason: ready ? null : AuthStrings.teamFill.tr(),
          onPressed: ready ? () => _next(cubit) : null,
        ),
      ],
    );
  }

  Widget _clinicsStep(BuildContext context, TeamEnterState s, TeamEnterCubit cubit) {
    final List<TeamClinic> shown = s.shown;
    return AppDialog(
      title: AuthStrings.teamChooseClinic.tr(),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (s.failure != null) _failure(context, s.failure!),
          AppTextField(
            key: const ValueKey<String>('team_search'),
            label: AuthStrings.teamSearch.tr(),
            kind: AppTextFieldKind.search,
            autofocus: true,
            enabled: !s.busy,
            onChanged: cubit.search,
          ),
          const SizedBox(height: AppSizes.s12),
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSizes.s16),
              child: Text(
                AuthStrings.teamNoClinics.tr(),
                textAlign: TextAlign.center,
                style: context.type.body.copyWith(color: context.colors.textMuted),
              ),
            ),
          for (final TeamClinic clinic in shown)
            AppListTile(
              key: ValueKey<String>('team_clinic_${clinic.id}'),
              title: clinic.name,
              leading: const Icon(AppIcons.settings, size: 20),
              trailing: Icon(AppIcons.chevronEnd(context), size: 18),
              onPressed: s.busy ? null : () => _enter(cubit, clinic),
            ),
        ],
      ),
      actions: <Widget>[
        AppButton(
          key: const ValueKey<String>('team_back'),
          label: CommonStrings.back.tr(),
          icon: AppIcons.back(context),
          variant: AppButtonVariant.ghost,
          isLoading: s.busy,
          onPressed: s.busy ? null : cubit.back,
        ),
      ],
    );
  }
}
