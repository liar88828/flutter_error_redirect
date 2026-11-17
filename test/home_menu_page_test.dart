import 'package:flutter/material.dart';
import 'package:flutter_error_redirect/screens/firebase_debug_page.dart';
import 'package:flutter_error_redirect/screens/home_menu_page.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('renders Firebase home menu without API configurations', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: HomeMenuPage()));
    await tester.pumpAndSettle();

    expect(find.text('Error Redirect'), findsOneWidget);
    expect(find.text('Firebase Notifications'), findsOneWidget);
    expect(find.text('Firebase Debug'), findsOneWidget);
    expect(find.text('Tap test'), findsOneWidget);
    expect(find.text('Add API'), findsNothing);
    expect(find.text('No API configurations saved yet.'), findsNothing);
  });

  testWidgets('Firebase Debug button navigates to FirebaseDebugPage', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: HomeMenuPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Firebase Debug'));
    await tester.pumpAndSettle();

    expect(find.byType(FirebaseDebugPage), findsOneWidget);
  });
}
