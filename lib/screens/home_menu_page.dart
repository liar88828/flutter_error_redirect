import 'package:material_ui/material_ui.dart';

import '../core/auth_session.dart';
import '../models/fcm_message_record.dart';
import '../services/error_polling_service.dart';
import '../services/firebase_messaging_service.dart';
import '../widgets/error_app_list_card.dart';
import 'app_error_classes_page.dart';
import 'firebase_debug_page.dart';
import 'scan_qr_login_screen.dart';

class HomeMenuPage extends StatelessWidget {
  const HomeMenuPage({super.key});

  Future<void> _openFirebaseDebug(BuildContext context) async {
    await Navigator.push<void>(context, MaterialPageRoute<void>(builder: (_) => const FirebaseDebugPage()));
  }

  Future<void> _openScanQrLogin(BuildContext context) async {
    final approved = await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(builder: (_) => const ScanQrLogin()),
    );
    if (approved == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Web login approved')));
    }
  }

  Future<void> _signOut() async {
    await AuthSession.instance.logout();
  }

  Future<void> _openAppErrors(BuildContext context, String appName) async {
    await Navigator.push<void>(context, MaterialPageRoute<void>(builder: (_) => AppErrorClassesPage(appName: appName)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Error Redirect'),
      actions: [
        IconButton(
          tooltip: 'Scan QR Login',
          onPressed: () => _openScanQrLogin(context),
          icon: const Icon(Icons.qr_code_scanner),
        ),
        TextButton.icon(
          onPressed: () => _openFirebaseDebug(context),
          icon: const Icon(Icons.notifications_active_outlined),
          label: const Text('Firebase Debug'),
        ),
        IconButton(tooltip: 'Tap test', onPressed: showTapTestNotif, icon: const Icon(Icons.touch_app_outlined)),
        IconButton(tooltip: 'Sign out', onPressed: _signOut, icon: const Icon(Icons.logout)),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ValueListenableBuilder<List<FcmMessageRecord>>(
          valueListenable: savedFcmMessagesNotifier,
          builder: (context, messages, _) => ErrorAppListCard(
            messages: messages,
            title: 'Received Messages',
            onRefresh: loadSavedFcmMessages,
            onClear: clearSavedFcmMessages,
            onDeleteAppMessages: deleteSavedFcmMessages,
            onTapApp: (appName) => _openAppErrors(context, appName),
          ),
        ),
      ],
    ),
  );
}
