import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_error_redirect/firebase_options.dart';
import 'package:flutter_error_redirect/services/firebase_messaging_service.dart';
import 'package:flutter_test/flutter_test.dart';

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

  test('parseFcmTapTarget extracts errorId and optional configId', () {
    const valid = RemoteMessage(data: {'id': '15', 'config_id': '3'});
    const invalid = RemoteMessage(data: {'id': 'not-a-number'});

    expect(parseFcmTapTarget(valid), (errorId: 15, configId: 3));
    expect(parseFcmTapTarget(invalid), isNull);
  });
}
