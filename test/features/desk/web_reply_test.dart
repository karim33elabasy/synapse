import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/region/web_replies.dart';
import 'package:synapse/features/desk/data/web_reply_source.dart';
import 'package:synapse/features/desk/presentation/widgets/web_reply_sheet.dart';

/// specs/031 C: the WhatsApp reply to a website request.
void main() {
  test('a line whose word has no value is left out; unknown words stay', () {
    expect(
      WebReplies.render('Hi {name}\nMap: {map}\n\n\nBye {nick}', <String, String?>{'name': 'Mona'}),
      'Hi Mona\n\nBye {nick}',
    );
  });

  test('the clinic text wins over the default; links are checked', () {
    final WebReplies r = WebReplies.fromMap(const <String, Object?>{
      'confirm': <String, Object?>{'ar': 'تم {day}', 'en': ''},
      'booking_link': 'https://clinic.example/book',
      'map_link': 'not a link',
    });
    expect(r.template(WebReplyKind.confirmed, 'ar'), 'تم {day}');
    expect(r.template(WebReplyKind.confirmed, 'en'), WebReplies.defaultConfirm['en']);
    expect(r.bookingLink, 'https://clinic.example/book');
    expect(r.mapLink, isNull);
  });

  test('confirmed: goes to the number owner, names the child, map from the branch address', () {
    final String text = webReplyText(
      replies: const WebReplies(),
      r: const WebReplyRequest(
        kind: WebReplyKind.confirmed,
        contactId: 'c',
        phone: '+201000000001',
        recipient: 'Mona Ali',
        patient: 'Omar Ali',
      ),
      f: const WebReplyFacts(
        date: '2026-12-12',
        time: '17:30',
        doctor: 'Dr Hany',
        branch: 'Maadi',
        branchAddress: '9 Road 9',
        clinic: 'Smile',
      ),
      lang: 'en',
    );
    expect(text, contains('Hello Mona,'));
    expect(text, contains('for Omar Ali is confirmed'));
    expect(text, contains('with Dr Hany'));
    expect(text, contains('Where: Maadi - 9 Road 9'));
    expect(text, contains('maps.google.com'));
    expect(text, endsWith('Smile'));
  });

  test('declined without a booking link drops that line and keeps the reason', () {
    final String text = webReplyText(
      replies: const WebReplies(),
      r: const WebReplyRequest(
        kind: WebReplyKind.declined,
        contactId: 'c',
        phone: '+201000000001',
        recipient: 'Mona',
        patient: 'Mona',
        reason: 'the doctor is away that day',
      ),
      f: const WebReplyFacts(),
      lang: 'en',
    );
    expect(text, contains('the doctor is away that day'));
    expect(text, isNot(contains('pick another time')));
  });
}
