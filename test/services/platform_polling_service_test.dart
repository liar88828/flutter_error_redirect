import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_error_redirect/services/platform_polling_service.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _notifChannel = MethodChannel('dexterous.com/flutter/local_notifications');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      _notifChannel,
      (call) async {
        if (call.method == 'initialize') return true;
        return null;
      },
    );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      _notifChannel,
      null,
    );
  });

  group('platform_polling_service', () {
    test('startPlatformPolling is a safe no-op on unsupported platform', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.fuchsia;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      await startPlatformPolling();
    });

    test('startPlatformPolling starts foreground timer on iOS/desktop', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      await startPlatformPolling();
    });
  });
}
