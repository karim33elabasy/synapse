import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/inbox/domain/entities/conversation_entity.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_codes.dart';
import 'package:synapse/features/inbox/presentation/widgets/same_person_hint.dart';

ConversationEntity _c(
  String id,
  String contact,
  String? name, {
  bool lead = true,
  InboxChannel channel = InboxChannel.whatsapp,
}) => ConversationEntity(
  id: id,
  identityId: 'i$id',
  address: '+2010$id',
  contactId: contact,
  name: name,
  isLead: lead,
  channel: channel,
);

void main() {
  test('a lead who wrote on another channel under the same name is offered', () {
    final ConversationEntity wa = _c('1', 'a', 'Karim Adel');
    final ConversationEntity fb = _c('2', 'b', 'كريم عادل', channel: InboxChannel.messenger);
    final ConversationEntity fb2 = _c('3', 'c', 'Karim  adel', channel: InboxChannel.messenger);
    expect(SamePersonHint.candidate(wa, <ConversationEntity>[fb2])?.id, '3');
    expect(
      SamePersonHint.candidate(wa, <ConversationEntity>[fb]),
      isNull,
      reason: 'Arabic against Latin spelling is not guessed',
    );
  });

  test('a lead and a patient are offered; two patients never; the same person never', () {
    final ConversationEntity lead = _c('1', 'a', 'Mona Samir');
    final ConversationEntity patient = _c('2', 'b', 'Mona Samir', lead: false);
    expect(SamePersonHint.candidate(lead, <ConversationEntity>[patient])?.id, '2');
    expect(SamePersonHint.candidate(patient, <ConversationEntity>[lead])?.id, '1');
    final ConversationEntity patient2 = _c('3', 'c', 'Mona Samir', lead: false);
    expect(SamePersonHint.candidate(patient, <ConversationEntity>[patient2]), isNull);
    final ConversationEntity same = _c('4', 'a', 'Mona Samir');
    expect(SamePersonHint.candidate(lead, <ConversationEntity>[same, lead]), isNull);
  });

  test('a single first name or an unnamed thread is not enough', () {
    expect(
      SamePersonHint.candidate(_c('1', 'a', 'Mona'), <ConversationEntity>[_c('2', 'b', 'Mona')]),
      isNull,
    );
    expect(
      SamePersonHint.candidate(_c('1', 'a', null), <ConversationEntity>[_c('2', 'b', 'Mona Ali')]),
      isNull,
    );
  });
}
