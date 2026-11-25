import 'package:synapse/core/utils/whatsapp_link.dart';
import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/licence/domain/entities/licence_contact.dart';
import 'package:synapse/core/usecases/main_usecase.dart';

enum RenewalChannel { call, whatsapp }

class OpenRenewalParams {
  const OpenRenewalParams({required this.channel, required this.contact, required this.message});

  final RenewalChannel channel;
  final LicenceContact contact;

  /// The ready-made WhatsApp text, already in the user's language.
  final String message;
}

/// Opens the phone dialer or WhatsApp with a ready message (FR-022). Never throws: a link that
/// cannot be opened gives [CannotOpenLinkFailure] and the UI falls back to showing the number.
class OpenRenewalContact extends MainUsecase<Unit, OpenRenewalParams> {
  const OpenRenewalContact({required this.launch});

  /// `url_launcher`'s `launchUrl`, injected so tests need no platform channel.
  final Future<bool> Function(Uri uri) launch;

  /// The link for [p], or null when the contact has no usable number.
  static Uri? linkFor(OpenRenewalParams p) {
    switch (p.channel) {
      case RenewalChannel.call:
        final String phone = p.contact.phone.replaceAll(RegExp(r'[^0-9+]'), '');
        return phone.isEmpty ? null : Uri(scheme: 'tel', path: phone);
      case RenewalChannel.whatsapp:
        final String digits = p.contact.whatsappDigits;
        if (digits.isEmpty) {
          return null;
        }
        return WhatsappLink.web(digits, text: p.message);
    }
  }

  @override
  Future<Either<Failure, Unit>> call({required OpenRenewalParams params}) async {
    final Uri? uri = linkFor(params);
    if (uri == null) {
      return const Left<Failure, Unit>(CannotOpenLinkFailure());
    }
    try {
      final bool ok = await launch(uri);
      return ok
          ? const Right<Failure, Unit>(unit)
          : const Left<Failure, Unit>(CannotOpenLinkFailure());
    } on Object {
      return const Left<Failure, Unit>(CannotOpenLinkFailure());
    }
  }
}
