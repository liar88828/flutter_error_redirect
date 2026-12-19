import 'package:flutter/services.dart';
import 'package:flutter_error_redirect/core/api.dart';
import 'package:flutter_error_redirect/widgets/auth_api_settings_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _secureStorageChannel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    final store = <String, String>{};
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      _secureStorageChannel,
      (call) async {
        final args = (call.arguments as Map?) ?? const {};
        switch (call.method) {
          case 'write':
            store[args['key'] as String] = args['value'] as String;
            return null;
          case 'read':
            return store[args['key'] as String];
          case 'delete':
            store.remove(args['key'] as String);
            return null;
          default:
            return null;
        }
      },
    );
  });

  tearDown(() async {
    await AuthApiConfig.reset();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      _secureStorageChannel,
      null,
    );
  });

  Future<void> openDialog(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () => showAuthApiSettingsDialog(context),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  group('showAuthApiSettingsDialog', () {
    testWidgets('rejects an invalid URL', (tester) async {
      await openDialog(tester);

      await tester.enterText(find.widgetWithText(TextFormField, 'API Base URL'), 'not-a-url');
      await tester.tap(find.text('Save'));
      await tester.pump();

      expect(find.text('Enter a valid http:// or https:// URL'), findsOneWidget);
    });

    testWidgets('saves a new URL and updates AuthApiConfig', (tester) async {
      await openDialog(tester);

      await tester.enterText(find.widgetWithText(TextFormField, 'API Base URL'), 'http://172.16.14.245:8000/api/');
      await tester.enterText(find.widgetWithText(TextFormField, 'Host Header (optional)'), 'short-url.test');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(AuthApiConfig.currentBaseUrl, 'http://172.16.14.245:8000/api');
      expect(AuthApiConfig.currentHost, 'short-url.test');
      expect(AuthApiConfig.baseUrlNotifier.value, 'http://172.16.14.245:8000/api');
      expect(find.textContaining('API URL set to http://172.16.14.245:8000/api'), findsOneWidget);
    });

    testWidgets('Cancel closes without changing the URL', (tester) async {
      final before = AuthApiConfig.currentBaseUrl;
      await openDialog(tester);

      await tester.enterText(find.widgetWithText(TextFormField, 'API Base URL'), 'http://10.0.0.1/api');
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(find.text('API Settings'), findsNothing);
      expect(AuthApiConfig.currentBaseUrl, before);
    });

    testWidgets('Reset restores the default URL', (tester) async {
      await AuthApiConfig.save(baseUrl: 'http://10.0.0.9/api');
      await openDialog(tester);

      await tester.tap(find.text('Reset'));
      await tester.pumpAndSettle();

      expect(AuthApiConfig.currentBaseUrl, AuthApiConfig.defaultBaseUrl);
    });
  });
}
