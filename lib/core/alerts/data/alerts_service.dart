import 'dart:async';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:synapse/core/utils/app_logger.dart';

/// Raises an operating-system notification (a Windows toast). Optional: the in-app list
/// is the alert, the toast is an extra.
abstract class AlertsService {
  /// [route] is where a click on the toast takes the person ([AlertTaps]).
  Future<void> show({required int id, required String title, String? body, String? route});
}

/// Clicks on toasts that carry a route: the app listens once and opens the route (specs/016 T026).
abstract final class AlertTaps {
  static final StreamController<String> _taps = StreamController<String>.broadcast();

  static Stream<String> get stream => _taps.stream;

  static void add(String? route) {
    if (route != null && route.startsWith('/')) {
      _taps.add(route);
    }
  }
}

class LocalNotificationsAlertsService implements AlertsService {
  LocalNotificationsAlertsService();

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  Future<bool>? _ready;

  Future<bool> _init() async {
    try {
      final bool? ok = await _plugin.initialize(
        settings: const InitializationSettings(
          windows: WindowsInitializationSettings(
            appName: 'SYNAPSE',
            appUserModelId: 'Synapse.Clinic.App',
            guid: '8d1c4a5e-3b7f-4c62-9a14-6f2b0e5d7c31',
          ),
          linux: LinuxInitializationSettings(defaultActionName: 'Open'),
        ),
        // A click on a toast while the app runs opens what it is about.
        onDidReceiveNotificationResponse: (NotificationResponse r) => AlertTaps.add(r.payload),
      );
      return ok ?? false;
    } catch (e) {
      AppLogger.warn('notifications unavailable: ${e.runtimeType}');
      return false;
    }
  }

  @override
  Future<void> show({required int id, required String title, String? body, String? route}) async {
    _ready ??= _init();
    if (!await _ready!) {
      return;
    }
    await _plugin.show(id: id, title: title, body: body, payload: route);
  }
}
