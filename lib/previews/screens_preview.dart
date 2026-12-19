import 'package:flutter/widget_previews.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../models/fcm_message_record.dart';
import '../screens/app_error_classes_page.dart';
import '../screens/error_detail_page.dart';
import '../screens/error_list_page.dart';
import '../screens/firebase_debug_page.dart';
import '../screens/home_menu_page.dart';
import '../screens/login_screen.dart';
import '../screens/root_screen.dart';
import '../screens/scan_qr_login_screen.dart';

@Preview(group: 'Screens', name: 'AppErrorClassesPage - Sample Errors', size: Size(412, 892))
Widget previewAppErrorClassesPage() {
  const sampleRecords = <FcmMessageRecord>[
    FcmMessageRecord(
      id: 1,
      messageId: 'prev-err-1',
      title: '[Billing] TimeoutException',
      body: 'Payment gateway timed out after 30s',
      data: {
        'id': '0',
        'app': 'Billing',
        'class': r'App\Exceptions\TimeoutException',
        'message': 'Payment gateway timed out after 30s',
        'file': '/app/Services/StripeGateway.php',
        'line': '88',
        'level': 'critical',
      },
      receivedAt: '2026-12-19T10:15:00+00:00',
    ),
    FcmMessageRecord(
      id: 2,
      messageId: 'prev-err-2',
      title: '[Billing] TimeoutException',
      body: 'Retry attempt #2 failed',
      data: {
        'id': '0',
        'app': 'Billing',
        'class': r'App\Exceptions\TimeoutException',
        'message': 'Retry attempt #2 failed',
        'file': '/app/Services/StripeGateway.php',
        'line': '104',
        'level': 'error',
      },
      receivedAt: '2026-12-19T10:16:00+00:00',
    ),
    FcmMessageRecord(
      id: 3,
      messageId: 'prev-err-3',
      title: '[Billing] RateLimitWarning',
      body: 'Approaching API rate limit (85%)',
      data: {
        'id': '0',
        'app': 'Billing',
        'class': 'RateLimitWarning',
        'message': 'Approaching API rate limit (85%)',
        'file': '/app/Http/Middleware/Throttle.php',
        'line': '42',
        'level': 'warning',
      },
      receivedAt: '2026-12-19T10:20:00+00:00',
    ),
  ];

  final notifier = ValueNotifier<List<FcmMessageRecord>>(sampleRecords);
  return AppErrorClassesPage(
    appName: 'Billing',
    messagesListenable: notifier,
    readMessages: () => notifier.value,
    onDeleteMessages: (_) {},
    onRefresh: () {},
  );
}

@Preview(group: 'Screens', name: 'AppErrorClassesPage - Empty', size: Size(412, 892))
Widget previewAppErrorClassesPageEmpty() {
  final notifier = ValueNotifier<List<FcmMessageRecord>>(const []);
  return AppErrorClassesPage(
    appName: 'Billing',
    messagesListenable: notifier,
    readMessages: () => notifier.value,
    onRefresh: () {},
  );
}

@Preview(group: 'Screens', name: 'ErrorDetailPage', size: Size(412, 892))
Widget previewErrorDetailPage() {
  const sampleRecord = FcmMessageRecord(
    id: 0,
    messageId: 'prev-detail-1',
    title: '[Billing] TimeoutException',
    body: 'Payment gateway timed out after 30s',
    data: {
      'id': '0',
      'app': 'Billing',
      'class': r'App\Exceptions\TimeoutException',
      'message': 'Payment gateway timed out after 30s',
      'file': '/app/Services/StripeGateway.php',
      'line': '88',
      'deduplication_key': 'stripe-timeout-88',
      'url': 'https://short-url.test/api/checkout',
      'method': 'POST',
      'user_id': '42',
      'ip': '172.16.14.245',
      'count': '5',
      'trace': '#0 /app/Services/StripeGateway.php(88): charge()\n#1 /app/Http/Controllers/CheckoutController.php(31): store()',
      'created_at': '2026-12-19T10:15:00+00:00',
      'updated_at': '2026-12-19T10:20:00+00:00',
    },
    receivedAt: '2026-12-19T10:15:00+00:00',
  );

  return const ErrorDetailPage(id: 0, initialRecord: sampleRecord);
}

@Preview(group: 'Screens', name: 'ErrorListPage', size: Size(412, 892))
Widget previewErrorListPage() => const ErrorListPage();

@Preview(group: 'Screens', name: 'FirebaseDebugPage', size: Size(412, 892))
Widget previewFirebaseDebugPage() => const FirebaseDebugPage();

@Preview(group: 'Screens', name: 'HomeMenuPage', size: Size(412, 892))
Widget previewHomeMenuPage() => const HomeMenuPage();

@Preview(group: 'Screens', name: 'LoginScreen', size: Size(412, 892))
Widget previewLoginScreen() => const LoginScreen();

@Preview(group: 'Screens', name: 'Root - Logged Out', size: Size(412, 892))
Widget previewRootLoggedOut() => ProviderScope(
  overrides: [
    authStateProvider.overrideWith((_) => Stream<Map<String, dynamic>?>.value(null)),
  ],
  child: const Root(),
);

@Preview(group: 'Screens', name: 'Root - Logged In', size: Size(412, 892))
Widget previewRootLoggedIn() => ProviderScope(
  overrides: [
    authStateProvider.overrideWith(
      (_) => Stream<Map<String, dynamic>?>.value({'name': 'Operator', 'email': 'op@short-url.test'}),
    ),
  ],
  child: const Root(),
);

@Preview(group: 'Screens', name: 'ScanQrLogin', size: Size(412, 892))
Widget previewScanQrLogin() => const ScanQrLogin();
