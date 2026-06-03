import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  static Future<void> initialize() async {
    if (_initialized) return;

    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
      defaultPresentAlert: true,
      defaultPresentBadge: true,
      defaultPresentSound: true,
    );

    const initSettings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: iosSettings,
    );

    await _plugin.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        print('[Notification] Tap sur notification: ${response.payload}');
      },
    );

    // Demande explicite de permission iOS
    final iosImpl = _plugin
        .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>();
    if (iosImpl != null) {
      final granted = await iosImpl.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      print('[Notification] Permission iOS accordée: $granted');
    }

    _initialized = true;
    print('[Notification] Service initialisé');
  }

  static Future<void> showResult({
    required int id,
    required String answer,
    String? explanation,
  }) async {
    await initialize();

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
      interruptionLevel: InterruptionLevel.active,
    );

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'code_route_answers',
        'Réponses du Code de la Route',
        channelDescription: 'Notifications des réponses QCM',
        importance: Importance.max,
        priority: Priority.max,
      ),
      iOS: iosDetails,
    );

    final title = '📝 Réponses: $answer';
    final body = explanation ?? '';
    print('[Notification] Envoi id=$id: "$title" | "$body"');

    // Délai 1 seconde pour éviter les problèmes de timing en release
    await Future.delayed(const Duration(seconds: 1));

    try {
      await _plugin.show(id, title, body, details);
      print('[Notification] show() OK');
    } catch (e) {
      print('[Notification] Erreur show(): $e');
    }
  }
}
