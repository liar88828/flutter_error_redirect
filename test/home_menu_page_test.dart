import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_error_redirect/screens/api_simulator_page.dart';
import 'package:flutter_error_redirect/screens/error_list_page.dart';
import 'package:flutter_error_redirect/screens/home_menu_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('renders all API configs and passes tapped config ID', (tester) async {
    SharedPreferences.setMockInitialValues({
      'api_configs_json': jsonEncode([
        {
          'id': 11,
          'name': 'Production',
          'api_url': 'https://prod.example/api',
          'api_token': 'prod-token',
          'is_active': true,
        },
        {
          'id': 22,
          'name': 'Staging',
          'api_url': 'https://staging.example/api',
          'api_token': 'staging-token',
          'is_active': false,
        },
      ]),
    });

    await tester.pumpWidget(const MaterialApp(home: HomeMenuPage()));
    await tester.pumpAndSettle();

    expect(find.text('Production'), findsOneWidget);
    expect(find.text('Staging'), findsOneWidget);
    expect(find.text('Test connection'), findsNWidgets(2));

    await tester.tap(find.text('Staging'));
    await tester.pumpAndSettle();

    final page = tester.widget<ErrorListPage>(find.byType(ErrorListPage));
    expect(page.configId, 22);
  });

  testWidgets('edit button opens the configuration modal', (tester) async {
    SharedPreferences.setMockInitialValues({
      'api_configs_json': jsonEncode([
        {
          'id': 11,
          'name': 'Production',
          'api_url': 'https://prod.example/api',
          'api_token': 'prod-token',
          'is_active': true,
        },
      ]),
    });

    await tester.pumpWidget(const MaterialApp(home: HomeMenuPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Edit API configuration'));
    await tester.pumpAndSettle();

    expect(find.text('Edit API Configuration'), findsOneWidget);
    final nameField = tester.widget<TextFormField>(find.byType(TextFormField).first);
    expect(nameField.controller?.text, 'Production');
  });

  testWidgets('Add API button opens the create configuration modal', (tester) async {
    SharedPreferences.setMockInitialValues({'api_configs_json': jsonEncode([])});

    await tester.pumpWidget(const MaterialApp(home: HomeMenuPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add API'));
    await tester.pumpAndSettle();

    expect(find.text('Add API Configuration'), findsOneWidget);
  });

  testWidgets('API simulator opens with the active API request URL', (tester) async {
    SharedPreferences.setMockInitialValues({
      'api_configs_json': jsonEncode([
        {
          'id': 11,
          'name': 'Production',
          'api_url': 'https://prod.example/api',
          'api_token': 'prod-token',
          'is_active': true,
        },
      ]),
    });

    await tester.pumpWidget(const MaterialApp(home: HomeMenuPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('API simulator'));
    await tester.pumpAndSettle();

    expect(find.byType(ApiSimulatorPage), findsOneWidget);
    expect(find.text('https://prod.example/api/error-logs'), findsOneWidget);
  });

  testWidgets('Test connection calls the API ping endpoint and displays pong', (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({
      'api_configs_json': jsonEncode([
        {
          'id': 11,
          'name': 'Production',
          'api_url': 'http://some-api.test/api',
          'api_token': 'test-token',
          'is_active': true,
        },
      ]),
    });

    await http.runWithClient(
      () async {
        await tester.pumpWidget(const MaterialApp(home: HomeMenuPage()));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Test connection'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump();

        expect(find.text('API connection successful'), findsOneWidget);
        expect(find.textContaining('pong'), findsOneWidget);
        expect(find.byType(ErrorListPage), findsNothing);
        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();
      },
      () => MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.toString(), 'http://some-api.test/api/ping');
        expect(request.headers['X-Api-Key'], 'test-token');
        return http.Response('pong', 200, reasonPhrase: 'OK');
      }),
    );
  });

  testWidgets('home status icon enables an API without disabling others', (tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({
      'api_configs_json': jsonEncode([
        {
          'id': 11,
          'name': 'Production',
          'api_url': 'https://prod.example/api',
          'api_token': 'prod-token',
          'is_active': true,
        },
        {
          'id': 22,
          'name': 'Staging',
          'api_url': 'https://staging.example/api',
          'api_token': 'staging-token',
          'is_active': false,
        },
      ]),
    });

    await tester.pumpWidget(const MaterialApp(home: HomeMenuPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.api_outlined));
    await tester.pumpAndSettle();
    expect(find.byType(ErrorListPage), findsNothing);

    final preferences = await SharedPreferences.getInstance();
    await tester.pumpAndSettle();
    final savedConfigs = jsonDecode(preferences.getString('api_configs_json')!) as List<dynamic>;
    expect(savedConfigs.where((config) => (config as Map)['is_active'] == true), hasLength(2));
  });

  testWidgets('active status chip can turn an API off independently', (tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({
      'api_configs_json': jsonEncode([
        {
          'id': 11,
          'name': 'Production',
          'api_url': 'https://prod.example/api',
          'api_token': 'prod-token',
          'is_active': true,
        },
        {
          'id': 22,
          'name': 'Staging',
          'api_url': 'https://staging.example/api',
          'api_token': 'staging-token',
          'is_active': true,
        },
      ]),
    });

    await tester.pumpWidget(const MaterialApp(home: HomeMenuPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(FilterChip).last);
    await tester.pumpAndSettle();

    final preferences = await SharedPreferences.getInstance();
    final savedConfigs = jsonDecode(preferences.getString('api_configs_json')!) as List<dynamic>;
    expect(
      savedConfigs.where((config) => (config as Map)['is_active'] == true).map((config) => (config as Map)['id']),
      [11],
    );
  });
}
