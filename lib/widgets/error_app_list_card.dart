import 'package:material_ui/material_ui.dart';

import '../models/fcm_message_record.dart';

class ErrorAppListCard extends StatelessWidget {
  const ErrorAppListCard({
    super.key,
    required this.messages,
    required this.title,
    this.emptyText = 'No FCM messages saved yet.',
    this.onRefresh,
    this.onClear,
    this.onDeleteAppMessages,
    required this.onTapApp,
  });

  final List<FcmMessageRecord> messages;
  final String title;
  final String emptyText;
  final VoidCallback? onRefresh;
  final VoidCallback? onClear;
  final ValueChanged<List<FcmMessageRecord>>? onDeleteAppMessages;
  final ValueChanged<String> onTapApp;

  @override
  Widget build(BuildContext context) {
    final groupedByApp = FcmMessageRecord.groupByAppAndClass(messages);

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
                    '$title (${messages.length})',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (onRefresh != null)
                  IconButton(
                    tooltip: 'Refresh',
                    onPressed: onRefresh,
                    icon: const Icon(Icons.refresh),
                  ),
                if (onClear != null && messages.isNotEmpty)
                  TextButton.icon(
                    onPressed: onClear,
                    icon: const Icon(Icons.clear_all),
                    label: const Text('Clear'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (groupedByApp.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(emptyText),
              )
            else
              ...groupedByApp.entries.map((appEntry) {
                final appName = appEntry.key;
                final classesMap = appEntry.value;
                final appItems = classesMap.values.expand((list) => list).toList();

                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ListTile(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    leading: Icon(Icons.apps, color: Theme.of(context).colorScheme.primary),
                    title: Text(
                      appName,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      '${classesMap.length} ${classesMap.length == 1 ? 'class' : 'classes'} · '
                      '${appItems.length} ${appItems.length == 1 ? 'error' : 'errors'}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Chip(
                          label: Text('${appItems.length}'),
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                        ),
                        if (onDeleteAppMessages != null)
                          IconButton(
                            tooltip: 'Delete app messages',
                            icon: const Icon(Icons.delete_outline, size: 20),
                            onPressed: () => onDeleteAppMessages!(appItems),
                          ),
                        const Icon(Icons.chevron_right),
                      ],
                    ),
                    onTap: () => onTapApp(appName),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
