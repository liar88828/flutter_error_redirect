import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../models/fcm_message_record.dart';
import '../services/error_polling_service.dart';
import '../services/firebase_messaging_service.dart';
import 'firebase_debug_page.dart';

class HomeMenuPage extends StatelessWidget {
  const HomeMenuPage({super.key});

  Future<void> _openFirebaseDebug(BuildContext context) async {
    await Navigator.push<void>(context, MaterialPageRoute<void>(builder: (_) => const FirebaseDebugPage()));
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
        const SizedBox(height: 16),
        ValueListenableBuilder<List<FcmMessageRecord>>(
          valueListenable: savedFcmMessagesNotifier,
          builder: (context, messages, _) {
            final grouped = FcmMessageRecord.groupByTitle(messages);

            return Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Received Messages (${messages.length})',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Refresh',
                          onPressed: loadSavedFcmMessages,
                          icon: const Icon(Icons.refresh),
                        ),
                        if (messages.isNotEmpty)
                          TextButton.icon(
                            onPressed: clearSavedFcmMessages,
                            icon: const Icon(Icons.clear_all),
                            label: const Text('Clear'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (grouped.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Text('No FCM messages saved yet.'),
                      )
                    else
                      ...grouped.entries.map((entry) {
                        final title = entry.key;
                        final items = entry.value;
                        final latest = items.first;

                        return ExpansionTile(
                          tilePadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            radius: 14,
                            child: Text('${items.length}', style: const TextStyle(fontSize: 12)),
                          ),
                          title: Text(title),
                          subtitle: Text(
                            '${latest.body}\n${latest.receivedAt}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: IconButton(
                            tooltip: 'Delete group',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => deleteSavedFcmMessagesByTitle(title),
                          ),
                          children: items.map((item) {
                            return ListTile(
                              dense: true,
                              contentPadding: const EdgeInsets.only(left: 16, right: 8),
                              title: Text(item.body),
                              subtitle: SelectableText(
                                'receivedAt: ${item.receivedAt}\n'
                                'messageId: ${item.messageId ?? 'n/a'}\n'
                                'data: ${jsonEncode(item.data)}',
                              ),
                            );
                          }).toList(),
                        );
                      }),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    ),
  );
}
