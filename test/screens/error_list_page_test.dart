import 'dart:convert';

import 'package:flutter_error_redirect/models/api_config.dart';
import 'package:flutter_error_redirect/repositories/api_config_repository_provider.dart';
import 'package:flutter_error_redirect/screens/error_list_page.dart';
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

  group('ErrorListPage', () {
    testWidgets('renders Error logs title', (tester) async {
      await http.runWithClient(() async {
        await tester.pumpWidget(const MaterialApp(home: ErrorListPage()));
        await tester.pump();
        expect(find.text('Error logs'), findsOneWidget);
      }, () => MockClient((_) async => http.Response('{"data":[],"current_page":1,"last_page":1}', 200)));
    });

    testWidgets('loads error logs from API and supports delete', (tester) async {
      await apiConfigRepository.create(
        const ApiConfig(name: 'LocalTest', apiUrl: 'http://mock.test/api', apiToken: 'tok', isActive: true),
      );

      var deleted = false;
      await http.runWithClient(() async {
        await tester.pumpWidget(const MaterialApp(home: ErrorListPage()));
        await tester.pumpAndSettle();

        expect(find.text('Gateway timed out'), findsOneWidget);

        await tester.tap(find.byType(PopupMenuButton<String>));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();

        expect(find.text('Delete error log?'), findsOneWidget);
        await tester.tap(find.text('Delete').last);
        await tester.pumpAndSettle();

        expect(deleted, isTrue);
      }, () => MockClient((request) async {
            if (request.method == 'GET' && request.url.path.endsWith('/error-logs')) {
              return http.Response(
                jsonEncode({
                  'data': [
                    {
                      'id': 1,
                      'app': 'Billing',
                      'class': r'App\Exceptions\TimeoutException',
                      'message': 'Gateway timed out',
                      'file': '/app/Stripe.php',
                      'line': 42,
                      'count': 3,
                    },
                  ],
                  'current_page': 1,
                  'last_page': 1,
                }),
                200,
              );
            }
            if (request.method == 'DELETE' && request.url.path.endsWith('/error-logs/1')) {
              deleted = true;
              return http.Response(jsonEncode({'ok': true}), 200);
            }
            return http.Response('Not found', 404);
          }));
    });

    testWidgets('loads next page on Load page 2 tap', (tester) async {
      await apiConfigRepository.create(
        const ApiConfig(name: 'LocalTest', apiUrl: 'http://mock.test/api', apiToken: 'tok', isActive: true),
      );

      await http.runWithClient(() async {
        await tester.pumpWidget(const MaterialApp(home: ErrorListPage()));
        await tester.pumpAndSettle();

        expect(find.text('Page 1 error'), findsOneWidget);
        await tester.ensureVisible(find.text('Load page 2'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Load page 2'));
        await tester.pumpAndSettle();
        expect(find.text('Page 2 error'), findsOneWidget);
      }, () => MockClient((request) async {
            final page = request.url.queryParameters['page'] ?? '1';
            if (page == '1') {
              return http.Response(
                jsonEncode({
                  'data': [
                    {
                      'id': 1,
                      'app': 'Billing',
                      'class': 'TimeoutException',
                      'message': 'Page 1 error',
                      'file': '/app/Stripe.php',
                      'line': 42,
                      'count': 1,
                    },
                  ],
                  'current_page': 1,
                  'last_page': 2,
                  'next_page_url': 'http://mock.test/api/error-logs?page=2',
                }),
                200,
              );
            }
            return http.Response(
              jsonEncode({
                'data': [
                  {
                    'id': 2,
                    'app': 'Billing',
                    'class': 'QueryException',
                    'message': 'Page 2 error',
                    'file': '/app/Db.php',
                    'line': 10,
                    'count': 1,
                  },
                ],
                'current_page': 2,
                'last_page': 2,
                'next_page_url': null,
              }),
              200,
            );
          }));
    });

    testWidgets('shows error state when API fails', (tester) async {
      await apiConfigRepository.create(
        const ApiConfig(name: 'LocalTest', apiUrl: 'http://mock.test/api', apiToken: 'tok', isActive: true),
      );

      await http.runWithClient(() async {
        await tester.pumpWidget(const MaterialApp(home: ErrorListPage()));
        await tester.pumpAndSettle();

        expect(find.text('Could not load error logs'), findsOneWidget);
        expect(find.text('Try again'), findsOneWidget);
      }, () => MockClient((_) async => http.Response('Server error', 500)));
    });

    testWidgets('shows empty state when no logs exist', (tester) async {
      await apiConfigRepository.create(
        const ApiConfig(name: 'LocalTest', apiUrl: 'http://mock.test/api', apiToken: 'tok', isActive: true),
      );

      await http.runWithClient(() async {
        await tester.pumpWidget(const MaterialApp(home: ErrorListPage()));
        await tester.pumpAndSettle();

        expect(find.text('No error logs yet'), findsOneWidget);
      }, () => MockClient((_) async => http.Response('{"data":[],"next_page_url":null}', 200)));
    });

    testWidgets('resolves a log and handles load-more error', (tester) async {
      await apiConfigRepository.create(
        const ApiConfig(name: 'LocalTest', apiUrl: 'http://mock.test/api', apiToken: 'tok', isActive: true),
      );

      var resolvedCalled = false;
      await http.runWithClient(() async {
        await tester.pumpWidget(const MaterialApp(home: ErrorListPage()));
        await tester.pumpAndSettle();

        await tester.tap(find.byType(PopupMenuButton<String>));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Mark resolved'));
        await tester.pumpAndSettle();
        expect(resolvedCalled, isTrue);

        await tester.ensureVisible(find.text('Load page 2'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Load page 2'));
        await tester.pumpAndSettle();
        expect(find.text('Could not load more logs', skipOffstage: false), findsOneWidget);
      }, () => MockClient((request) async {
            if (request.method == 'PATCH' && request.url.path.endsWith('/error-logs/1/resolve')) {
              resolvedCalled = true;
              return http.Response('{"ok":true}', 200);
            }
            if (request.url.queryParameters['page'] == '2') {
              return http.Response('Server error', 500);
            }
            return http.Response(
              jsonEncode({
                'data': [
                  {
                    'id': 1,
                    'app': 'Billing',
                    'class': 'TimeoutException',
                    'message': 'First error',
                    'file': '/app/Stripe.php',
                    'line': 42,
                    'count': 1,
                  },
                ],
                'next_page_url': 'http://mock.test/api/error-logs?page=2',
              }),
              200,
            );
          }));
    });
  });
}
