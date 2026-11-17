import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:provider/provider.dart';
import 'package:synapse/core/licence/presentation/licence_cubit.dart';

/// Whether the licence lets this clinic save changes right now. A form keeps what was typed and
/// only disables Save while this is false; the strip says why (FR-016). Screens built without a
/// licence cubit above them (a unit test, the gallery) can write.
///
/// Call it in `build`, so the button follows the licence when it changes.
class LicenceWriteScope {
  const LicenceWriteScope._();

  static bool canWrite(BuildContext context) {
    try {
      return context.select<LicenceCubit, bool>((LicenceCubit c) => c.state.canWrite);
    } on ProviderNotFoundException {
      return true;
    }
  }

  /// The same answer, read once: for tap handlers and other callbacks outside `build`, where
  /// `canWrite` (a `select`) is not allowed.
  static bool canWriteNow(BuildContext context) {
    try {
      return context.read<LicenceCubit>().state.canWrite;
    } on ProviderNotFoundException {
      return true;
    }
  }
}
