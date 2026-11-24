import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/automation/domain/entities/message_template.dart';
import 'package:synapse/features/automation/domain/params/template_params.dart';

/// The clinic's messages (specs/017 US2). Writing works offline (`merge_row`); talking to Meta (submit, refresh,
/// delete at Meta) needs the internet and goes through `wa-templates`.
abstract class TemplatesRepo {
  /// Every message that is not deleted, newest version of each key first; a version under review is attached to
  /// the approved one it will replace.
  Stream<Either<Failure, List<MessageTemplateEntity>>> watchTemplates();

  /// The clinic's country, its prices, the connection and whether the PC is online.
  Stream<Either<Failure, TemplatesContext>> watchContext();

  /// Saves (see [SaveTemplateParams]); returns the id of the row written (a new version has a new id).
  Future<Either<Failure, String>> save({required SaveTemplateParams params});

  /// A draft never sent to Meta is removed here; any other goes through Meta (online).
  Future<Either<Failure, Unit>> delete({required MessageTemplateEntity template});

  /// Online: sends a draft or rejected template to Meta; returns its new status code.
  Future<Either<Failure, String>> submit({required String templateId});

  /// Online: reads Meta's decisions of one template, or of all the clinic's templates when [templateId] is null;
  /// returns how many changed.
  Future<Either<Failure, int>> refresh({String? templateId});

  /// The values of the variables for a person (their names, the clinic's name and phone…), for the Inbox's send.
  Future<Either<Failure, Map<String, String>>> valuesFor({String? contactId});
}
