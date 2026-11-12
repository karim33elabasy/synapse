import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/auth/manager/draft_registry.dart';
import 'package:synapse/core/auth/manager/session_bloc.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/draft_scope.dart';

/// "Switch user" (Ctrl+Shift+L): the screen locks and the next person unlocks with their own
/// PIN. If a form holds typed text the first person is asked once; on yes the forms close
/// without saving, so nothing typed is ever saved under the next person's name. The next person
/// always lands on Patients, never on the previous person's open file.
Future<void> switchUser(BuildContext context) async {
  final DraftRegistry? drafts = DraftScope.maybeOf(context);
  if (drafts != null && drafts.hasDrafts) {
    final bool discard = await showAppConfirm(
      context,
      title: PatientsStrings.discardTitle.tr(),
      body: PatientsStrings.discardBody.tr(),
      confirmLabel: PatientsStrings.discardConfirm.tr(),
      cancelLabel: PatientsStrings.discardKeep.tr(),
      danger: true,
    );
    if (!discard || !context.mounted) {
      return;
    }
    drafts.discardAll();
  }
  if (!context.mounted) {
    return;
  }
  context.go(AppRoutes.patients);
  context.read<SessionBloc>().add(const SwitchUserRequested());
}
