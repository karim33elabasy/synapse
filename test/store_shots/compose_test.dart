import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/widgets/app_icons.dart';

import '../helpers/pump_app.dart';

/// Frames the raw store shots (store_shots_test.dart) for the Microsoft Store: a brand
/// background, a headline, the app in a window, and one callout. 3840x2160 PNG.
///   STORE_SHOTS=1 STORE_SHOTS_OUT=build/store_shots flutter test test/store_shots/compose_test.dart
void main() {
  final bool run = Platform.environment['STORE_SHOTS'] == '1';
  final String out = Platform.environment['STORE_SHOTS_OUT'] ?? 'build/store_shots';

  for (final String lang in copy.keys) {
    testWidgets('compose $lang', (WidgetTester tester) async {
      final Directory raw = Directory('$out/raw/$lang');
      if (!raw.existsSync()) {
        return;
      }
      final File callFile = File('${raw.path}/call.json');
      final Map<String, dynamic> call = callFile.existsSync()
          ? jsonDecode(callFile.readAsStringSync()) as Map<String, dynamic>
          : <String, dynamic>{};
      final List<Shot> shots = copy[lang]!;
      for (int i = 0; i < shots.length; i++) {
        final Shot s = shots[i];
        final File img = File('${raw.path}/${s.source}.png');
        if (!img.existsSync()) {
          continue;
        }
        await setSurface(tester, const Size(1920, 1080));
        final GlobalKey key = GlobalKey();
        final ui.Image shot = (await tester.runAsync(() async {
          final ui.Codec codec = await ui.instantiateImageCodec(img.readAsBytesSync());
          return (await codec.getNextFrame()).image;
        }))!;
        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            home: RepaintBoundary(
              key: key,
              child: Frame(
                shot: shot,
                s: s,
                rtl: lang.startsWith('ar'),
                callText: s.callout == Callout.voice ? _callLine(lang, call) : null,
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.runAsync(() async {
          final RenderRepaintBoundary b =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final ui.Image image = await b.toImage(pixelRatio: 2);
          final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
          Directory('$out/final/$lang').createSync(recursive: true);
          File(
            '$out/final/$lang/${i + 1}-${s.source}.png',
          ).writeAsBytesSync(data!.buffer.asUint8List());
        });
      }
    }, skip: !run);
  }
}

String _callLine(String lang, Map<String, dynamic> c) {
  final String t = '${c['ticket'] ?? 'A-8'}';
  final String p = '${c['patient'] ?? ''}';
  final String d = '${c['doctor'] ?? ''}';
  switch (lang) {
    case 'ar-EG':
      return '$t · $p\nاتفضل عند د. $d';
    case 'ar-SA':
      return '$t · $p\nتفضلي عند د. $d';
    default:
      return '$t · $p\nplease go in to Dr $d';
  }
}

enum Callout { none, offline, voice }

class Shot {
  const Shot(this.source, this.title, this.sub, {this.callout = Callout.none, this.badge});

  final String source;
  final String title;
  final String sub;
  final Callout callout;
  final String? badge;
}

const Map<String, List<Shot>> copy = <String, List<Shot>>{
  'ar-EG': <Shot>[
    Shot(
      'desk',
      'الاستقبال كله في شاشة واحدة',
      'الدكاترة والدور والفلوس قدامك لحظة بلحظة',
      callout: Callout.offline,
      badge: 'شغال من غير نت',
    ),
    Shot(
      'desk_calling',
      'نادي المريض بالصوت، عربي وإنجليزي',
      'من سماعات الكمبيوتر على طول، باسمه ورقمه واسم الدكتور',
      callout: Callout.voice,
    ),
    Shot('calendar', 'احجز المواعيد في ثواني', 'بالمعاد أو بالفترة أو بأسبقية الحضور'),
    Shot(
      'money',
      'حسابات الدكاترة مظبوطة لآخر قرش',
      'نسبة، مرتب ونسبة، بالكشف، أو حد أدنى مضمون، والصرف بضغطة',
    ),
    Shot('doctors', 'تقارير اليوم والشهر بضغطة', 'اطبعها أو صدّرها PDF وExcel'),
  ],
  'ar-SA': <Shot>[
    Shot(
      'desk',
      'الاستقبال كامل في شاشة وحدة',
      'الأطباء والدور والمبالغ أمامك لحظة بلحظة',
      callout: Callout.offline,
      badge: 'يعمل بدون إنترنت',
    ),
    Shot(
      'desk_calling',
      'نادِ المراجع بالصوت، عربي وإنجليزي',
      'من سماعات الجهاز مباشرة، باسمه ورقمه واسم الطبيب',
      callout: Callout.voice,
    ),
    Shot('calendar', 'احجز المواعيد في ثوانٍ', 'بالموعد أو بالفترة أو حسب أسبقية الحضور'),
    Shot(
      'money',
      'مستحقات الأطباء دقيقة حتى آخر هللة',
      'نسبة، راتب ونسبة، بالكشفية، أو حد أدنى مضمون، والصرف بضغطة',
    ),
    Shot('doctors', 'تقارير اليوم والشهر بضغطة زر', 'اطبعها أو صدّرها PDF وExcel'),
  ],
  'en': <Shot>[
    Shot(
      'desk',
      'Your whole front desk on one screen',
      'Doctors, queue and cash, live all day',
      callout: Callout.offline,
      badge: 'Works offline',
    ),
    Shot(
      'desk_calling',
      'Call patients by voice, in Arabic and English',
      'Straight from the PC speakers, with name, number and doctor',
      callout: Callout.voice,
    ),
    Shot(
      'calendar',
      'Book appointments in seconds',
      'By time, by session, or first come, first served',
    ),
    Shot(
      'money',
      'Doctor pay, right to the cent',
      'Percent, salary plus percent, per visit or a guaranteed minimum',
    ),
    Shot('doctors', 'Daily and monthly reports in one click', 'Print, or export to PDF and Excel'),
  ],
};

const Color _navy = Color(0xFF0B1533);
const Color _blue = Color(0xFF2F5BEA);
const Color _teal = Color(0xFF14B8A6);

class Frame extends StatelessWidget {
  const Frame({required this.shot, required this.s, required this.rtl, this.callText, super.key});

  final ui.Image shot;
  final Shot s;
  final bool rtl;
  final String? callText;

  @override
  Widget build(BuildContext context) {
    const double winW = 1520;
    const double winH = winW * 810 / 1440 + 36;
    return Directionality(
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      child: DefaultTextStyle(
        style: TextStyle(
          fontFamily: rtl ? 'IBMPlexSansArabic' : 'IBMPlexSans',
          fontFamilyFallback: const <String>['IBMPlexSansArabic', 'IBMPlexSans'],
          decoration: TextDecoration.none,
        ),
        child: Container(
          width: 1920,
          height: 1080,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[Color(0xFF16245A), _navy, Color(0xFF1C3FAE)],
              stops: <double>[0, 0.55, 1],
            ),
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              // Soft glow behind the window.
              Positioned(
                left: 160,
                top: 120,
                child: Container(
                  width: 1600,
                  height: 1000,
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      colors: <Color>[_blue.withValues(alpha: 0.55), _blue.withValues(alpha: 0)],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: 56,
                child: Column(
                  children: <Widget>[
                    Text(
                      s.title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 64,
                        height: 1.2,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      s.sub,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 30,
                        height: 1.3,
                        fontWeight: FontWeight.w500,
                        color: Colors.white.withValues(alpha: 0.78),
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: (1920 - winW) / 2,
                top: 262,
                child: _Window(shot: shot, width: winW, height: winH),
              ),
              if (s.callout == Callout.offline && s.badge != null)
                PositionedDirectional(
                  end: 110,
                  top: 222,
                  child: _Chip(icon: AppIcons.syncOffline, text: s.badge!),
                ),
              if (s.callout == Callout.voice && callText != null)
                PositionedDirectional(end: 70, top: 236, child: _VoiceBubble(text: callText!)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Window extends StatelessWidget {
  const _Window({required this.shot, required this.width, required this.height});

  final ui.Image shot;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.6), width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: <Widget>[
          // A Windows title bar (always left-to-right, like the real one).
          Directionality(
            textDirection: TextDirection.ltr,
            child: Container(
              height: 36,
              color: const Color(0xFFF3F4F7),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: <Color>[_blue, _teal]),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Text(
                    'Synapse Medical',
                    style: TextStyle(fontSize: 14, color: Color(0xFF374151)),
                  ),
                  const Spacer(),
                  for (final IconData i in <IconData>[Icons.remove, Icons.crop_square, Icons.close])
                    Padding(
                      padding: const EdgeInsets.only(left: 26),
                      child: Icon(i, size: 16, color: const Color(0xFF4B5563)),
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            child: RawImage(image: shot, fit: BoxFit.cover, alignment: Alignment.topCenter),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(40)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(8),
            decoration: const BoxDecoration(color: Color(0xFFE6FAF7), shape: BoxShape.circle),
            child: Icon(icon, size: 28, color: const Color(0xFF0F9F8F)),
          ),
          const SizedBox(width: 14),
          Text(
            text,
            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: _navy),
          ),
        ],
      ),
    );
  }
}

class _VoiceBubble extends StatelessWidget {
  const _VoiceBubble({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 560,
      padding: const EdgeInsets.fromLTRB(26, 22, 26, 22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: <Color>[_blue, Color(0xFF4C6FF0)]),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: Colors.white.withValues(alpha: 0.35), width: 2),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 76,
            height: 76,
            decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
            child: const Icon(AppIcons.speaker, size: 40, color: _blue),
          ),
          const SizedBox(width: 26),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 28,
                height: 1.35,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
