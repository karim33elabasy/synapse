import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/support/domain/support_info.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/whatsapp_link.dart';
import 'package:synapse/features/support/domain/params/open_support_params.dart';
import 'package:synapse/features/support/domain/repo/support_repo.dart';

/// The support details, live.
class WatchSupportUsecase extends StreamUsecase<SupportInfo, NoParams> {
  const WatchSupportUsecase({required this.repo});

  final SupportRepo repo;

  @override
  Stream<Either<Failure, SupportInfo>> call({required NoParams params}) => repo.watchSupport();
}

/// Calls a phone (`tel:`), opens WhatsApp (WhatsApp Web, the owner's decision of 2026-11-25), writes
/// an email (`mailto:`) or opens a link. Never throws: a link that cannot be opened gives
/// [CannotOpenLinkFailure] and the screen leaves the value to copy.
class OpenSupportUsecase extends MainUsecase<Unit, OpenSupportParams> {
  const OpenSupportUsecase({required this.launch});

  /// `url_launcher`'s `launchUrl`, injected so tests need no platform channel.
  final Future<bool> Function(Uri uri) launch;

  /// The link for [p], or null when its value is not usable.
  static Uri? linkFor(OpenSupportParams p) {
    final String v = p.value.trim();
    switch (p.channel) {
      case SupportChannel.call:
        return SupportRules.numberOk(v, whatsapp: false) ? Uri(scheme: 'tel', path: v) : null;
      case SupportChannel.whatsapp:
        return SupportRules.numberOk(v, whatsapp: true)
            ? WhatsappLink.web(v, text: p.message)
            : null;
      case SupportChannel.email:
        return SupportRules.emailOk(v) ? Uri(scheme: 'mailto', path: v) : null;
      case SupportChannel.link:
        final Uri? u = Uri.tryParse(v);
        return u != null && u.scheme == 'https' && u.host.isNotEmpty ? u : null;
    }
  }

  @override
  Future<Either<Failure, Unit>> call({required OpenSupportParams params}) async {
    final Uri? uri = linkFor(params);
    if (uri == null) {
      return const Left<Failure, Unit>(CannotOpenLinkFailure());
    }
    try {
      return await launch(uri)
          ? const Right<Failure, Unit>(unit)
          : const Left<Failure, Unit>(CannotOpenLinkFailure());
    } on Object {
      return const Left<Failure, Unit>(CannotOpenLinkFailure());
    }
  }
}
