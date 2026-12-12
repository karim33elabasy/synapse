import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/manager/session_bloc.dart';

/// Who sees a patient's files (specs/031 decision B): patients.view + patients.files, the same rule as the server's
/// `can_read_patient_files` (RLS, sync stream, storage). Adding also needs patients.edit or visits.record.
abstract final class PatientFilesAccess {
  /// True without a session above (widget tests); the server still refuses rows and files.
  static bool canRead(BuildContext context) {
    final SessionBloc? bloc = context.read<SessionBloc?>();
    if (bloc == null) {
      return true;
    }
    final SessionState s = bloc.state;
    return s is SessionUnlocked &&
        s.member.can(Permission.patientsView) &&
        s.member.can(Permission.patientsFiles);
  }
}
