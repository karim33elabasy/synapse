import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/single_child_widget.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/licence/domain/entities/licence_contact.dart';
import 'package:synapse/core/licence/domain/entities/licence_result.dart';
import 'package:synapse/core/licence/domain/entities/licence_state.dart';
import 'package:synapse/core/licence/domain/entities/licence_strip.dart';
import 'package:synapse/core/licence/domain/entities/licence_view.dart';
import 'package:synapse/core/licence/domain/usecases/open_renewal_contact.dart';
import 'package:synapse/core/licence/presentation/licence_cubit.dart';
import 'package:synapse/core/licence/presentation/read_only_page.dart';
import 'package:synapse/core/licence/presentation/widgets/licence_app_strip.dart';
import 'package:synapse/core/licence/presentation/widgets/licence_write_scope.dart';
import 'package:synapse/core/strings/licence_strings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';

import '../../helpers/pump_app.dart';

class _Watch extends StreamUsecase<LicenceView, NoParams> {
  _Watch(this.controller);
  final StreamController<Either<Failure, LicenceView>> controller;
  @override
  Stream<Either<Failure, LicenceView>> call({required NoParams params}) => controller.stream;
}

class _Tick extends MainUsecase<Unit, NoParams> {
  @override
  Future<Either<Failure, Unit>> call({required NoParams params}) async =>
      const Right<Failure, Unit>(unit);
}

LicenceView _view({required LicenceState state, DateTime? endsOn, LicenceStrip? strip}) {
  final bool write = state != LicenceState.expired && state != LicenceState.suspended;
  return LicenceView(
    rule: LicenceResult(
      state: state,
      endsOn: endsOn,
      graceUntil: null,
      daysLeft: null,
      canWrite: write,
      canPrint: state != LicenceState.suspended,
      canExport: true,
      pendingStatus: null,
      hasRow: true,
    ),
    offlineDays: 0,
    offlineReadOnly: false,
    clockLooksWrong: false,
    strip: strip ?? const NoStrip(),
    period: null,
    contact: LicenceContact.builtIn,
  );
}

LicenceView _expired() => _view(
  state: LicenceState.expired,
  endsOn: DateTime.utc(2026, 11, 3),
  strip: ExpiredStrip(DateTime.utc(2026, 11, 3)),
);

LicenceView _active() => _view(state: LicenceState.active, endsOn: DateTime.utc(2027, 3, 1));

final List<_Harness> _open = <_Harness>[];

/// The cubit's one-minute save timer must be gone before the test ends.
void _tw(String name, Future<void> Function(WidgetTester tester) body) {
  testWidgets(name, (WidgetTester tester) async {
    await body(tester);
    for (final _Harness h in _open) {
      await h.cubit.close();
      await h.controller.close();
    }
    _open.clear();
  });
}

class _Harness {
  _Harness(this.controller)
    : cubit = LicenceCubit(watch: _Watch(controller), tick: _Tick())..start();
  final StreamController<Either<Failure, LicenceView>> controller;
  final LicenceCubit cubit;

  void push(LicenceView v) => controller.add(Right<Failure, LicenceView>(v));
}

Future<_Harness> _pump(
  WidgetTester tester, {
  required Widget body,
  required LicenceView first,
  Locale locale = const Locale('en'),
}) async {
  final StreamController<Either<Failure, LicenceView>> c =
      StreamController<Either<Failure, LicenceView>>.broadcast();
  final _Harness h = _Harness(c);
  _open.add(h);
  final GoRouter router = GoRouter(
    routes: <RouteBase>[
      GoRoute(
        path: '/',
        builder: (_, _) => Scaffold(body: body),
      ),
    ],
  );
  await pumpApp(
    tester,
    router: router,
    locale: locale,
    size: const Size(1280, 800),
    providers: <SingleChildWidget>[BlocProvider<LicenceCubit>.value(value: h.cubit)],
    settle: false,
  );
  h.push(first);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  return h;
}

void main() {
  group('expired strip', () {
    _tw('English: text, Gregorian date, Western digits', (WidgetTester tester) async {
      await _pump(tester, body: const LicenceAppStrip(), first: _expired());
      expect(find.text(LicenceStrings.actionRenew.tr()), findsOneWidget);
      expect(find.textContaining('2026'), findsOneWidget);
      expect(find.textContaining(RegExp('[٠-٩]')), findsNothing);
    });

    _tw('Arabic: Western digits, RTL, action on the left', (WidgetTester tester) async {
      await _pump(
        tester,
        body: const LicenceAppStrip(),
        first: _expired(),
        locale: const Locale('ar', 'EG'),
      );
      expect(find.textContaining(RegExp('[٠-٩]')), findsNothing);
      expect(find.textContaining('2026'), findsOneWidget);
      final Finder action = find.text(LicenceStrings.actionRenew.tr());
      expect(action, findsOneWidget);
      final Finder strip = find.byType(LicenceAppStrip);
      expect(
        tester.getCenter(action).dx,
        lessThan(tester.getCenter(strip).dx),
        reason: 'in RTL the action sits at the visual left',
      );
    });

    _tw('no strip when active', (WidgetTester tester) async {
      await _pump(tester, body: const LicenceAppStrip(), first: _active());
      expect(find.text(LicenceStrings.actionRenew.tr()), findsNothing);
    });
  });

  group('read-only page', () {
    _tw('shows reason and the four buttons', (WidgetTester tester) async {
      await _pump(tester, body: const ReadOnlyPage(), first: _expired());
      expect(find.text(LicenceStrings.readOnlyTitle.tr()), findsOneWidget);
      expect(find.text(LicenceStrings.readOnlyCall.tr()), findsOneWidget);
      expect(find.text(LicenceStrings.readOnlyWhatsapp.tr()), findsOneWidget);
      expect(find.text(LicenceStrings.readOnlyDetails.tr()), findsOneWidget);
      expect(find.text(LicenceStrings.readOnlyBack.tr()), findsOneWidget);
      expect(find.textContaining('2026'), findsOneWidget);
    });
  });

  group('save gating', () {
    Widget form(TextEditingController text) => Column(
      children: <Widget>[
        TextField(controller: text),
        Builder(
          builder: (BuildContext context) => ElevatedButton(
            onPressed: !LicenceWriteScope.canWrite(context) ? null : () {},
            child: const Text('Save'),
          ),
        ),
      ],
    );

    _tw('disabled when expired, text kept, enabled once active', (WidgetTester tester) async {
      final TextEditingController text = TextEditingController(text: 'Nour');
      addTearDown(text.dispose);
      final _Harness h = await _pump(tester, body: form(text), first: _expired());
      ElevatedButton save() => tester.widget<ElevatedButton>(find.byType(ElevatedButton));
      expect(save().onPressed, isNull);
      expect(text.text, 'Nour');

      h.push(_active());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(save().onPressed, isNotNull);
      expect(text.text, 'Nour');
    });
  });

  group('OpenRenewalContact.linkFor', () {
    const LicenceContact c = LicenceContact.builtIn;
    test('call gives a tel link', () {
      final Uri? u = OpenRenewalContact.linkFor(
        const OpenRenewalParams(channel: RenewalChannel.call, contact: c, message: 'hi'),
      );
      expect(u?.scheme, 'tel');
      expect(u?.path, '+201000000000');
    });

    test('whatsapp gives a WhatsApp Web link with the message', () {
      final Uri? u = OpenRenewalContact.linkFor(
        const OpenRenewalParams(channel: RenewalChannel.whatsapp, contact: c, message: 'a b'),
      );
      expect(u?.host, 'web.whatsapp.com');
      expect(u?.queryParameters['text'], 'a b');
    });

    test('no number gives null', () {
      const LicenceContact empty = LicenceContact(
        phone: '',
        whatsapp: '',
        hoursEn: '',
        hoursAr: '',
        methods: <PaymentMethod>[],
      );
      expect(
        OpenRenewalContact.linkFor(
          const OpenRenewalParams(channel: RenewalChannel.call, contact: empty, message: ''),
        ),
        isNull,
      );
    });
  });
}
