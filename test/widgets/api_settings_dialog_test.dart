import 'package:flutter_error_redirect/models/api_config.dart';
import 'package:flutter_error_redirect/repositories/api_config_repository_provider.dart';
import 'package:flutter_error_redirect/widgets/api_settings_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('ApiSettingsDialog', () {
    testWidgets('pre-fills existing ApiConfig and validates empty inputs', (tester) async {
      const config = ApiConfig(
        id: 1,
        name: 'Production',
        apiUrl: 'https://api.example.com',
        apiToken: 'secret-token',
      );

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: ApiSettingsDialog(config: config)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Production'), findsOneWidget);
      expect(find.text('https://api.example.com'), findsOneWidget);
      expect(find.text('secret-token'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).first, '');
      await tester.tap(find.text('Save'));
      await tester.pump();

      expect(find.text('Enter a configuration name'), findsOneWidget);
    });

    testWidgets('creates a new ApiConfig and toggles token visibility', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: ApiSettingsDialog()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Add API Configuration'), findsOneWidget);

      await tester.tap(find.byTooltip('Show token'));
      await tester.pump();

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Staging');
      await tester.enterText(fields.at(1), 'https://stage.example.com/api/');
      await tester.enterText(fields.at(2), 'stage-token');
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();

      final saved = await apiConfigRepository.getAll();
      expect(saved, hasLength(1));
      expect(saved.single.name, 'Staging');
      expect(saved.single.apiUrl, 'https://stage.example.com/api');
    });

    testWidgets('Cancel button closes dialog without saving', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () => showDialog<void>(context: context, builder: (_) => const ApiSettingsDialog()),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Add API Configuration'), findsNothing);
    });
  });
}
