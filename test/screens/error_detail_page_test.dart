import 'dart:convert';

import 'package:flutter_error_redirect/models/api_config.dart';
import 'package:flutter_error_redirect/models/fcm_message_record.dart';
import 'package:flutter_error_redirect/repositories/api_config_repository_provider.dart';
import 'package:flutter_error_redirect/screens/error_detail_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('ErrorDetailPage', () {
    testWidgets('renders initialRecord details without network call when id <= 0', (tester) async {
      const record = FcmMessageRecord(
        id: 0,
        messageId: 'd-1',
        title: '[Web] FatalError',
        body: 'Out of memory',
        data: {
          'id': '0',
          'app': 'Web',
          'class': 'FatalError',
          'message': 'Out of memory',
          'file': '/app/index.php',
          'line': '12',
          'ip': '10.0.0.1',
          'trace': '#0 /app/index.php(12): boot()',
        },
        receivedAt: '2026-12-19T10:00:00+00:00',
      );

      await tester.pumpWidget(
        const MaterialApp(home: ErrorDetailPage(id: 0, initialRecord: record)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Out of memory'), findsAtLeastNWidgets(1));
      expect(find.text('10.0.0.1'), findsOneWidget);
      expect(find.text('#0 /app/index.php(12): boot()'), findsOneWidget);
    });

    testWidgets('fetches error detail from API when id > 0', (tester) async {
      final configId = await apiConfigRepository.create(
        const ApiConfig(name: 'LocalTest', apiUrl: 'http://mock.test/api', apiToken: 'tok', isActive: true),
      );

      await http.runWithClient(() async {
        await tester.pumpWidget(
          MaterialApp(home: ErrorDetailPage(id: 5, configId: configId)),
        );
        await tester.pumpAndSettle();

        expect(find.text('Order failed'), findsAtLeastNWidgets(1));
        expect(find.text('#0 /app/Order.php(77): place()'), findsOneWidget);
      }, () => MockClient((_) async => http.Response(
            jsonEncode({
              'id': 5,
              'app': 'Orders',
              'class': 'RuntimeException',
              'message': 'Order failed',
              'file': '/app/Order.php',
              'line': 77,
              'trace': '#0 /app/Order.php(77): place()',
              'count': 2,
            }),
            200,
          )));
    });

    testWidgets('shows error view and Try again button when API fails', (tester) async {
      final configId = await apiConfigRepository.create(
        const ApiConfig(name: 'LocalTest', apiUrl: 'http://mock.test/api', apiToken: 'tok', isActive: true),
      );

      await http.runWithClient(() async {
        await tester.pumpWidget(
          MaterialApp(home: ErrorDetailPage(id: 9, configId: configId)),
        );
        await tester.pumpAndSettle();

        expect(find.text('Try again'), findsOneWidget);
      }, () => MockClient((_) async => http.Response('Server error', 500)));
    });
  });
}
