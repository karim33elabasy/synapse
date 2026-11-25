import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:synapse/core/strings/desk_strings.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_gradient_badge.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';

/// The word and the colour of a ticket's stage. The Desk, its "Dr X today" sheet and the Queue tab
/// all use these, so a patient reads the same everywhere.
(String, AppTone) ticketStatusLook(TicketStatus s) => switch (s) {
  TicketStatus.waiting => (DeskStrings.deskStWaiting, AppTone.info),
  TicketStatus.called => (DeskStrings.deskStCalled, AppTone.warning),
  TicketStatus.inRoom => (DeskStrings.deskInRoom, AppTone.primary),
  TicketStatus.done => (DeskStrings.deskStDone, AppTone.success),
  TicketStatus.left => (DeskStrings.deskStLeft, AppTone.danger),
  TicketStatus.undone => (DeskStrings.deskStBooked, AppTone.neutral),
};

/// The stage of a ticket as a chip.
class TicketStatusChip extends StatelessWidget {
  const TicketStatusChip({required this.status, super.key});

  final TicketStatus status;

  @override
  Widget build(BuildContext context) {
    final (String, AppTone) look = ticketStatusLook(status);
    return AppStatusChip(label: look.$1.tr(), tone: look.$2);
  }
}

/// A ticket's number: the one in the room is the highlight of the line, on the brand gradient;
/// every other ticket shows it as plain text.
class TicketNumberMark extends StatelessWidget {
  const TicketNumberMark({required this.ticket, super.key});

  final TicketEntity ticket;

  @override
  Widget build(BuildContext context) {
    if (ticket.status != TicketStatus.inRoom) {
      return Text(ticket.ticketNo, style: context.type.title);
    }
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: AppGradientBadge(text: ticket.ticketNo),
    );
  }
}
