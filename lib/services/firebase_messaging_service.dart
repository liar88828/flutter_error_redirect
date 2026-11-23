import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import '../firebase_options.dart';
import '../models/fcm_message_record.dart';
import '../repositories/fcm_message_repository.dart';
import 'error_polling_service.dart';

const String defaultFcmTopic = 'error-logs';

final ValueNotifier<String?> fcmTokenNotifier = ValueNotifier<String?>(null);
final ValueNotifier<String> fcmStatusNotifier = ValueNotifier<String>('Not initialized');
final ValueNotifier<List<RemoteMessage>> receivedFcmMessagesNotifier = ValueNotifier<List<RemoteMessage>>(
  <RemoteMessage>[],
);
final ValueNotifier<List<FcmMessageRecord>> savedFcmMessagesNotifier = ValueNotifier<List<FcmMessageRecord>>(
  <FcmMessageRecord>[],
);

StreamSubscription<RemoteMessage>? _onMessageSub;
StreamSubscription<RemoteMessage>? _onMessageOpenedAppSub;
StreamSubscription<String>? _onTokenRefreshSub;
bool _fcmInitialized = false;

bool get _isFcmSupportedPlatform =>
    kIsWeb ||
    defaultTargetPlatform == TargetPlatform.android ||
    defaultTargetPlatform == TargetPlatform.iOS ||
    defaultTargetPlatform == TargetPlatform.macOS;

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    if (!dotenv.isInitialized) {
      try {
        await dotenv.load(fileName: '.env');
      } catch (_) {}
    }
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    debugPrint('[FCM][Background] Received message id=${message.messageId}, data=${message.data}');

    await FcmMessageRepository.instance.insert(FcmMessageRecord.fromRemoteMessage(message));

    // When a message has no `notification` block (data-only), show a local notification.
    if (message.notification == null && message.data.isNotEmpty) {
      await showLocalNotificationFromMessage(message);
    }
  } catch (e, st) {
    debugPrint('[FCM][Background] Error handling message: $e\n$st');
  }
}

Future<void> initFirebaseMessaging({String topic = defaultFcmTopic}) async {
  if (_fcmInitialized) {
    return;
  }
  if (!_isFcmSupportedPlatform) {
    fcmStatusNotifier.value = 'Unsupported platform ($defaultTargetPlatform)';
    debugPrint('[FCM] Skipping initialization on unsupported platform $defaultTargetPlatform');
    return;
  }

  try {
    if (!dotenv.isInitialized) {
      try {
        await dotenv.load(fileName: '.env');
      } catch (_) {}
    }
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    }

    if (!kIsWeb) {
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
    }

    final messaging = FirebaseMessaging.instance;

    final settings = await messaging.requestPermission(alert: true, badge: true, sound: true);
    debugPrint('[FCM] Permission status: ${settings.authorizationStatus}');

    await messaging.setForegroundNotificationPresentationOptions(alert: true, badge: true, sound: true);

    _onTokenRefreshSub ??= messaging.onRegistered.listen((token) {
      fcmTokenNotifier.value = token;
      debugPrint('[FCM] Device token: $token');
    });

    await messaging.register();

    if (!kIsWeb && topic.trim().isNotEmpty) {
      await messaging.subscribeToTopic(topic.trim());
      debugPrint('[FCM] Subscribed to topic: ${topic.trim()}');
    }

    _onMessageSub ??= FirebaseMessaging.onMessage.listen((message) {
      debugPrint('[FCM][Foreground] Message received id=${message.messageId}, data=${message.data}');
      recordReceivedFcmMessage(message);
      showLocalNotificationFromMessage(message);
    });

    _onMessageOpenedAppSub ??= FirebaseMessaging.onMessageOpenedApp.listen((message) {
      debugPrint('[FCM][OpenedApp] Notification tapped: data=${message.data}');
      recordReceivedFcmMessage(message);
      _handleNotificationOpen(message);
    });

    final initialMessage = await messaging.getInitialMessage();
    if (initialMessage != null) {
      debugPrint('[FCM][InitialMessage] App launched from notification: data=${initialMessage.data}');
      recordReceivedFcmMessage(initialMessage);
      _handleNotificationOpen(initialMessage);
    }

    _fcmInitialized = true;
    fcmStatusNotifier.value = 'Initialized';
  } catch (e, st) {
    fcmStatusNotifier.value = 'Initialization failed: $e';
    debugPrint('[FCM] Initialization skipped or failed (missing Firebase config?): $e\n$st');
  }
}

Future<void> loadSavedFcmMessages() async {
  try {
    savedFcmMessagesNotifier.value = await FcmMessageRepository.instance.getAll();
  } catch (e) {
    debugPrint('[FCM] Failed to load saved messages: $e');
  }
}

void recordReceivedFcmMessage(RemoteMessage message) {
  receivedFcmMessagesNotifier.value = <RemoteMessage>[message, ...receivedFcmMessagesNotifier.value];

  final record = FcmMessageRecord.fromRemoteMessage(message);
  unawaited(
    FcmMessageRepository.instance.insert(record).then((saved) {
      savedFcmMessagesNotifier.value = <FcmMessageRecord>[saved, ...savedFcmMessagesNotifier.value];
    }),
  );
}

Future<void> clearSavedFcmMessages() async {
  await FcmMessageRepository.instance.clear();
  savedFcmMessagesNotifier.value = <FcmMessageRecord>[];
}

Future<void> deleteSavedFcmMessagesByTitle(String title) async {
  await FcmMessageRepository.instance.deleteByTitle(title);
  savedFcmMessagesNotifier.value = savedFcmMessagesNotifier.value.where((m) => m.title != title).toList();
}

Future<void> deleteSavedFcmMessages(List<FcmMessageRecord> targets) async {
  if (targets.isEmpty) return;

  final ids = targets.map((m) => m.id).whereType<int>().toList();
  if (ids.isNotEmpty) {
    await FcmMessageRepository.instance.deleteByIds(ids);
  }

  final targetSet = targets.toSet();
  final idSet = ids.toSet();
  savedFcmMessagesNotifier.value = savedFcmMessagesNotifier.value
      .where((m) => !targetSet.contains(m) && (m.id == null || !idSet.contains(m.id)))
      .toList();
}

Future<String?> refreshFcmToken() async {
  if (!_isFcmSupportedPlatform) {
    fcmStatusNotifier.value = 'Unsupported platform ($defaultTargetPlatform)';
    return null;
  }

  try {
    if (!dotenv.isInitialized) {
      try {
        await dotenv.load(fileName: '.env');
      } catch (_) {}
    }
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    }
    await initFirebaseMessaging();
    await FirebaseMessaging.instance.register();
    return fcmTokenNotifier.value;
  } catch (e) {
    fcmStatusNotifier.value = 'Token refresh failed: $e';
    return null;
  }
}

typedef LocalNotificationPresenter = Future<void> Function({
  required int id,
  required String title,
  required String body,
  String? payload,
});

({int id, String title, String body, String? payload}) buildFcmNotificationPayload(RemoteMessage message) {
  final data = message.data;
  final errorId = int.tryParse(data['id']?.toString() ?? '');
  final appName = data['app']?.toString();
  final errorClass = data['class']?.toString();
  final rawMessage = data['message']?.toString();

  final title =
      message.notification?.title ??
      (errorClass != null && errorClass.isNotEmpty
          ? '${appName != null && appName.isNotEmpty ? '[$appName] ' : ''}${shortClass(errorClass)}'
          : 'Error Alert');
  final body = message.notification?.body ?? rawMessage ?? 'A new error was recorded.';

  final configId = int.tryParse(data['config_id']?.toString() ?? '');
  final notificationId = (errorId != null && errorId > 0)
      ? errorId
      : (message.messageId?.hashCode ?? DateTime.now().millisecondsSinceEpoch) & 0x7fffffff;
  final payload = (errorId != null && errorId > 0) ? jsonEncode({'error_id': errorId, 'config_id': ?configId}) : null;

  return (id: notificationId, title: title, body: body, payload: payload);
}

Future<void> showLocalNotificationFromMessage(RemoteMessage message, {LocalNotificationPresenter? presenter}) async {
  final built = buildFcmNotificationPayload(message);
  final show = presenter ?? showErrorNotification;

  await show(id: built.id, title: built.title, body: built.body, payload: built.payload);
}

({int errorId, int? configId})? parseFcmTapTarget(RemoteMessage message) {
  final errorId = int.tryParse(message.data['id']?.toString() ?? '');
  if (errorId == null || errorId <= 0) {
    return null;
  }

  final configId = int.tryParse(message.data['config_id']?.toString() ?? '');
  return (errorId: errorId, configId: configId);
}

void _handleNotificationOpen(RemoteMessage message) {
  final target = parseFcmTapTarget(message);
  if (target == null) {
    debugPrint('[FCM] Cannot open detail page: missing numeric "id" in message data');
    return;
  }

  openErrorDetail(target.errorId, configId: target.configId);
}
