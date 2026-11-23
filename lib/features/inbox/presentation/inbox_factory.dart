import 'package:synapse/features/inbox/domain/usecases/inbox_usecases.dart';
import 'package:synapse/features/inbox/presentation/manager/inbox_list_cubit.dart';
import 'package:synapse/features/inbox/presentation/manager/person_cubit.dart';
import 'package:synapse/features/inbox/presentation/manager/thread_cubit.dart';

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
}
