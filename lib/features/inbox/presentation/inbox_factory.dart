import 'package:flutter/widgets.dart';
import 'package:synapse/features/inbox/domain/entities/conversation_entity.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_person.dart';
import 'package:synapse/features/inbox/domain/usecases/inbox_usecases.dart';
import 'package:synapse/features/inbox/presentation/manager/inbox_list_cubit.dart';
import 'package:synapse/features/inbox/presentation/manager/person_cubit.dart';
import 'package:synapse/features/inbox/presentation/manager/thread_cubit.dart';
import 'package:synapse/features/inbox/presentation/widgets/composer.dart';

/// What the Inbox route hands the screen: how to make its cubits, and what the member may do.
class InboxFactory {
  const InboxFactory({
    required this.createList,
    required this.createThread,
    required this.createPerson,
    required this.canReply,
    required this.canTag,
    required this.canEditPerson,
    this.discardMedia,
    this.registerLead,
    this.linkLead,
    this.linkSame,
    this.journeys,
    this.flows,
    this.rating,
    this.aiStrip,
    this.teamPanel,
    this.savedReplies,
    this.manageReplies,
    this.attach,
    this.fillReply,
  });

  final InboxListCubit Function() createList;
  final ThreadCubit Function(String conversationId) createThread;
  final PersonCubit Function(String contactId) createPerson;

  /// `inbox.reply`.
  final bool canReply;

  /// May add and remove tags here (`inbox.view` or `tags.manage`).
  final bool canTag;

  /// May switch "Do not message" (`patients.edit`).
  final bool canEditPerson;

  /// Deletes the temporary media copies when the Inbox closes.
  final DiscardMediaFilesUsecase? discardMedia;

  /// **Register as patient** for a lead (the patients' register sheet); null without
  /// `patients.create`. Given by the route, so the Inbox never reaches into another feature's screens.
  final void Function(BuildContext context, InboxPerson lead)? registerLead;

  /// **Link to an existing patient**; null without `patients.edit`.
  final void Function(BuildContext context, InboxPerson lead)? linkLead;

  /// "Same person?": joins the open conversation's person with the other one (a lead folded into a patient or
  /// into the other lead); null without `patients.edit`.
  final void Function(BuildContext context, ConversationEntity current, ConversationEntity other)?
  linkSame;

  /// The person's journeys in the person pane; null hides them.
  final Widget Function(String contactId)? journeys;

  /// The flows the person is inside, in the thread's header (specs/017 T032); null hides them.
  final Widget Function(String contactId, String name)? flows;

  /// The conversation's rating card in the person pane (specs/017 T049); null hides it.
  final Widget Function(String conversationId)? rating;

  /// The AI agent's state in the open conversation with Take over / Give back (specs/028); null hides it.
  final Widget Function(String conversationId)? aiStrip;

  /// Assign, internal notes, people on this number, a typed phone to confirm (specs/028 round 2); null hides it.
  final Widget Function(String conversationId, ValueChanged<String>? openPerson)? teamPanel;

  /// The clinic's saved replies for `/` in the composer; null turns them off.
  final Future<List<SavedReply>> Function()? savedReplies;

  /// Opens the saved replies list (add / edit / delete); null hides the link.
  final void Function(BuildContext context)? manageReplies;

  /// Photo or PDF in the open conversation (WhatsApp, Messenger, inside the 24 h window); null hides it.
  final void Function(BuildContext context, String conversationId)? attach;

  /// Fills {clinic}, {clinic_phone}, {next_appointment} in a saved reply; null leaves them as typed.
  final Future<String> Function(String conversationId, String body)? fillReply;
}
