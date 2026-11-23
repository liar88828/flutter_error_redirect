import 'package:material_ui/material_ui.dart';

import '../models/fcm_message_record.dart';
import '../services/error_polling_service.dart';
import '../services/firebase_messaging_service.dart';
import '../widgets/error_app_list_card.dart';
import 'app_error_classes_page.dart';
import 'firebase_debug_page.dart';

class HomeMenuPage extends StatelessWidget {
  const HomeMenuPage({super.key});

  Future<void> _openFirebaseDebug(BuildContext context) async {
    await Navigator.push<void>(context, MaterialPageRoute<void>(builder: (_) => const FirebaseDebugPage()));
  }

  Future<void> _openAppErrors(BuildContext context, String appName) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(builder: (_) => AppErrorClassesPage(appName: appName)),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Error Redirect'),
      actions: [
        IconButton(
          tooltip: 'Firebase debug',
          onPressed: () => _openFirebaseDebug(context),
          icon: const Icon(Icons.notifications_active_outlined),
        ),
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
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Firebase Notifications', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                ValueListenableBuilder<String>(
                  valueListenable: fcmStatusNotifier,
                  builder: (_, status, _) => Text('Status: $status'),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: () => _openFirebaseDebug(context),
                      icon: const Icon(Icons.notifications_active_outlined),
                      label: const Text('Firebase Debug'),
                    ),
                    ElevatedButton(onPressed: showTapTestNotif, child: const Text('Tap test')),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
