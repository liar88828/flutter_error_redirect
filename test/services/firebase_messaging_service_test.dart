import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_error_redirect/firebase_options.dart';
import 'package:flutter_error_redirect/models/fcm_message_record.dart';
import 'package:flutter_error_redirect/repositories/fcm_message_repository.dart';
import 'package:flutter_error_redirect/services/firebase_messaging_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('DefaultFirebaseOptions.web loads values from .env', () {
    dotenv.loadFromString(
      envString: '''
FIREBASE_WEB_API_KEY=test-api-key
FIREBASE_WEB_AUTH_DOMAIN=test-project.firebaseapp.com
FIREBASE_WEB_PROJECT_ID=test-project
FIREBASE_WEB_STORAGE_BUCKET=test-project.firebasestorage.app
FIREBASE_WEB_MESSAGING_SENDER_ID=1234567890
FIREBASE_WEB_APP_ID=1:1234567890:web:abcdef123456
FIREBASE_WEB_MEASUREMENT_ID=G-TEST1234
''',
    );

    final options = DefaultFirebaseOptions.web;
    expect(options.apiKey, 'test-api-key');
    expect(options.projectId, 'test-project');
    expect(options.messagingSenderId, '1234567890');
    expect(options.appId, '1:1234567890:web:abcdef123456');
    expect(options.authDomain, 'test-project.firebaseapp.com');
    expect(options.storageBucket, 'test-project.firebasestorage.app');
    expect(options.measurementId, 'G-TEST1234');
  });

  test('receives Laravel FCM notification + data message and presents local notification', () async {
    const message = RemoteMessage(
      messageId: 'msg-101',
      notification: RemoteNotification(
        title: '[LaravelApp] RuntimeException',
        body: 'Payment gateway timeout',
      ),
      data: <String, dynamic>{
        'id': '42',
        'app': 'LaravelApp',
        'class': r'RuntimeException',
        'message': 'Payment gateway timeout',
        'file': '/app/Services/PaymentService.php',
        'line': '88',
        'count': '1',
      },
    );

    int? presentedId;
    String? presentedTitle;
    String? presentedBody;
    String? presentedPayload;

    await showLocalNotificationFromMessage(
      message,
      presenter: ({
        required int id,
        required String title,
        required String body,
        String? payload,
      }) async {
        presentedId = id;
        presentedTitle = title;
        presentedBody = body;
        presentedPayload = payload;
      },
    );

    expect(presentedId, 42);
    expect(presentedTitle, '[LaravelApp] RuntimeException');
    expect(presentedBody, 'Payment gateway timeout');
    expect(jsonDecode(presentedPayload!), {'error_id': 42});
  });

  test('builds fallback notification content for data-only FCM message', () {
    const message = RemoteMessage(
      messageId: 'msg-102',
      data: <String, dynamic>{
        'id': '77',
        'app': 'BillingAPI',
        'class': r'Illuminate\Database\QueryException',
        'message': 'SQLSTATE[HY000]: Connection refused',
      },
    );

    final built = buildFcmNotificationPayload(message);

    expect(built.id, 77);
    expect(built.title, '[BillingAPI] QueryException');
    expect(built.body, 'SQLSTATE[HY000]: Connection refused');
    expect(jsonDecode(built.payload!), {'error_id': 77});
  });

  test('buildFcmNotificationPayload falls back to a generic alert without data', () {
    const message = RemoteMessage(messageId: 'm-empty');

    final built = buildFcmNotificationPayload(message);

    expect(built.title, 'Error Alert');
    expect(built.body, 'A new error was recorded.');
    expect(built.payload, isNull);
    expect(built.id, greaterThanOrEqualTo(0));
  });

  test('buildFcmNotificationPayload includes config_id in payload', () {
    const message = RemoteMessage(
      data: {'id': '9', 'config_id': '2', 'class': r'App\FooException', 'message': 'boom'},
    );

    final built = buildFcmNotificationPayload(message);

    expect(built.id, 9);
    expect(built.title, 'FooException');
    expect(jsonDecode(built.payload!), {'error_id': 9, 'config_id': 2});
  });

  test('parseFcmTapTarget extracts errorId and optional configId', () {
    const valid = RemoteMessage(data: {'id': '15', 'config_id': '3'});
    const invalid = RemoteMessage(data: {'id': 'not-a-number'});

    expect(parseFcmTapTarget(valid), (errorId: 15, configId: 3));
    expect(parseFcmTapTarget(invalid), isNull);
  });

  test('parseFcmTapTarget rejects non-positive ids', () {
    expect(parseFcmTapTarget(const RemoteMessage(data: {'id': '0'})), isNull);
    expect(parseFcmTapTarget(const RemoteMessage(data: {'id': '-4'})), isNull);
    expect(parseFcmTapTarget(const RemoteMessage()), isNull);
  });

  test('defaultFcmTopic is error-logs', () {
    expect(defaultFcmTopic, 'error-logs');
  });

  test('initFirebaseMessaging and refreshFcmToken report unsupported on Windows', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    await initFirebaseMessaging();
    expect(fcmStatusNotifier.value, contains('Unsupported platform'));

    final token = await refreshFcmToken();
    expect(token, isNull);
    expect(fcmStatusNotifier.value, contains('Unsupported platform'));
  });

  test('saved FCM message helpers load, delete by title, delete by list, and clear', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await FcmMessageRepository.instance.clear();
    receivedFcmMessagesNotifier.value = <RemoteMessage>[];
    savedFcmMessagesNotifier.value = <FcmMessageRecord>[];

    const m1 = RemoteMessage(messageId: 'fm-1', data: {'id': '1', 'app': 'A', 'class': 'Err1', 'message': 'one'});
    const m2 = RemoteMessage(messageId: 'fm-2', data: {'id': '2', 'app': 'B', 'class': 'Err2', 'message': 'two'});

    recordReceivedFcmMessage(m1);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    recordReceivedFcmMessage(m2);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    await loadSavedFcmMessages();
    expect(savedFcmMessagesNotifier.value, hasLength(2));

    await deleteSavedFcmMessagesByTitle('[A] Err1');
    expect(savedFcmMessagesNotifier.value.map((m) => m.title), ['[B] Err2']);

    await deleteSavedFcmMessages(savedFcmMessagesNotifier.value);
    expect(savedFcmMessagesNotifier.value, isEmpty);

    recordReceivedFcmMessage(m1);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await clearSavedFcmMessages();
    expect(savedFcmMessagesNotifier.value, isEmpty);
  });
}
