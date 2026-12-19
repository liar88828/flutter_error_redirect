import 'package:flutter/services.dart';
import 'package:flutter_error_redirect/core/auth_session.dart';
import 'package:flutter_error_redirect/screens/home_menu_page.dart';
import 'package:flutter_error_redirect/screens/login_screen.dart';
import 'package:flutter_error_redirect/screens/root_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _secureStorageChannel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');

void main() {
  group('Root', () {
    testWidgets('shows LoginScreen when unauthenticated', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateProvider.overrideWith((_) => Stream<Map<String, dynamic>?>.value(null)),
          ],
          child: const MaterialApp(home: Root()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
    });

    testWidgets('shows HomeMenuPage when authenticated', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateProvider.overrideWith(
              (_) => Stream<Map<String, dynamic>?>.value({'name': 'Operator', 'email': 'op@example.com'}),
            ),
          ],
          child: const MaterialApp(home: Root()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(HomeMenuPage), findsOneWidget);
    });

    testWidgets('shows a progress indicator while loading', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateProvider.overrideWith((_) => const Stream<Map<String, dynamic>?>.empty()),
          ],
          child: const MaterialApp(home: Root()),
        ),
      );
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('falls back to LoginScreen on stream error', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateProvider.overrideWith((_) => Stream<Map<String, dynamic>?>.error('boom')),
          ],
          child: const MaterialApp(home: Root()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
    });

    testWidgets('uses default authStateProvider and restores to LoginScreen when storage is empty', (tester) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        _secureStorageChannel,
        (_) async => null,
      );
      addTearDown(() async {
        await AuthSession.instance.clearLocalSession();
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
          _secureStorageChannel,
          null,
        );
      });

      await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: Root())));
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
    });
  });
}
