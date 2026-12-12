import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/support_strings.dart';
import 'package:synapse/core/support/domain/support_info.dart';
import 'package:synapse/features/support/domain/repo/support_repo.dart';
import 'package:synapse/features/support/domain/usecases/support_usecases.dart';
import 'package:synapse/features/support/presentation/manager/support_cubit.dart';
import 'package:synapse/features/support/presentation/support_screen.dart';

import '../../helpers/pump_app.dart';

class _Repo implements SupportRepo {
  _Repo(this.info);

  final SupportInfo info;

  @override
  Stream<Either<Failure, SupportInfo>> watchSupport() =>
      Stream<Either<Failure, SupportInfo>>.value(Right<Failure, SupportInfo>(info));
}

/// Made-up details only.
const SupportInfo _info = SupportInfo(
  phones: <SupportContact>[SupportContact(label: 'Sales', value: '+201001234567')],
  whatsapp: <SupportContact>[SupportContact(label: 'Support', value: '+201112223334')],
  emails: <SupportContact>[SupportContact(label: '', value: 'support@example.com')],
  availabilityEn: 'Sat to Thu, 9 am to 6 pm',
  availabilityAr: 'من السبت إلى الخميس',
  messageEn: 'Closed on public holidays.',
  social: <SupportNetwork, String>{
    SupportNetwork.instagram: 'https://instagram.com/example',
    SupportNetwork.website: 'https://example.com',
  },
);

Future<List<Uri>> _pump(
  WidgetTester tester,
  SupportInfo info, {
  Locale locale = const Locale('en'),
}) async {
  final List<Uri> opened = <Uri>[];
  final SupportCubit cubit = SupportCubit(
    watchSupportUsecase: WatchSupportUsecase(repo: _Repo(info)),
    openSupportUsecase: OpenSupportUsecase(
      launch: (Uri u) async {
        opened.add(u);
        return true;
      },
    ),
  )..watch();
  addTearDown(cubit.close);
  await pumpTranslatedComponent(
    tester,
    BlocProvider<SupportCubit>.value(value: cubit, child: const SupportScreen()),
    locale: locale,
    size: const Size(1100, 900),
  );
  await tester.pumpAndSettle();
  return opened;
}

void main() {
  testWidgets('nothing set: never an empty page, the support e-mail shows', (
    WidgetTester tester,
  ) async {
    await _pump(tester, SupportInfo.empty);
    expect(find.byKey(const ValueKey<String>('support_empty')), findsNothing);
    expect(find.text('support@bondxtech.com'), findsOneWidget);
  });

  testWidgets('F33: with an e-mail only, no empty Phone or WhatsApp heading shows', (
    WidgetTester tester,
  ) async {
    await _pump(
      tester,
      const SupportInfo(
        emails: <SupportContact>[SupportContact(label: '', value: 'support@example.com')],
      ),
    );
    expect(find.text('support@example.com'), findsOneWidget);
    expect(find.text(SupportStrings.phones.tr()), findsNothing);
    expect(find.text(SupportStrings.whatsapp.tr()), findsNothing);
  });

  testWidgets('lists phones, WhatsApp, email, hours, message and links, and opens them', (
    WidgetTester tester,
  ) async {
    final List<Uri> opened = await _pump(tester, _info);
    expect(find.text('+201001234567'), findsOneWidget);
    expect(find.text('Sales'), findsOneWidget);
    expect(find.text('support@example.com'), findsOneWidget);
    expect(find.text('Sat to Thu, 9 am to 6 pm'), findsOneWidget);
    expect(find.text('Closed on public holidays.'), findsOneWidget);

    await tester.tap(find.text('Call'));
    await tester.tap(find.text('Open WhatsApp'));
    await tester.tap(find.text('Write'));
    await tester.tap(find.byKey(const ValueKey<String>('support_social_instagram')));
    await tester.pumpAndSettle();
    expect(opened.map((Uri u) => u.scheme), <String>['tel', 'https', 'mailto', 'https']);
    expect(opened[0].toString(), 'tel:+201001234567');
    expect(opened[1].host, 'web.whatsapp.com');
    expect(opened[2].toString(), 'mailto:support@example.com');
    expect(opened[3].toString(), 'https://instagram.com/example');
  });

  testWidgets('Arabic shows the Arabic hours and falls back to the English message', (
    WidgetTester tester,
  ) async {
    await _pump(tester, _info, locale: const Locale('ar'));
    expect(find.text('من السبت إلى الخميس'), findsOneWidget);
    expect(find.text('Closed on public holidays.'), findsOneWidget);
    expect(find.text('المساعدة والدعم'), findsOneWidget);
  });
}
