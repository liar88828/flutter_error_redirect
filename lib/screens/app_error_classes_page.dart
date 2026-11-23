import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../models/fcm_message_record.dart';
import '../services/firebase_messaging_service.dart';
import 'error_detail_page.dart';

class AppErrorClassesPage extends StatelessWidget {
  const AppErrorClassesPage({
    super.key,
    required this.appName,
    this.messagesListenable,
    this.readMessages,
    this.onDeleteMessages,
    this.onRefresh,
  });

  final String appName;
  final Listenable? messagesListenable;
  final List<FcmMessageRecord> Function()? readMessages;
  final FutureOr<void> Function(List<FcmMessageRecord>)? onDeleteMessages;
  final VoidCallback? onRefresh;

  Future<void> _openDetail(BuildContext context, FcmMessageRecord item) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ErrorDetailPage(id: item.errorLogId ?? item.id ?? 0, initialRecord: item),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final listenable = messagesListenable ?? savedFcmMessagesNotifier;
    final refreshAction = onRefresh ?? (messagesListenable == null ? loadSavedFcmMessages : null);
    final deleteAction = onDeleteMessages ?? deleteSavedFcmMessages;

    return Scaffold(
      appBar: AppBar(
        title: Text(appName),
        actions: [
          if (refreshAction != null)
            IconButton(
              tooltip: 'Refresh',
              onPressed: refreshAction,
              icon: const Icon(Icons.refresh),
            ),
        ],
      ),
      body: ListenableBuilder(
        listenable: listenable,
        builder: (context, _) {
          final messages = readMessages?.call() ?? savedFcmMessagesNotifier.value;
          final groupedByApp = FcmMessageRecord.groupByAppAndClass(messages);
          final classesMap = groupedByApp[appName] ?? const <String, List<FcmMessageRecord>>{};

          if (classesMap.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.inbox_outlined, size: 48, color: Theme.of(context).colorScheme.primary),
                    const SizedBox(height: 12),
                    Text('No errors for $appName', style: Theme.of(context).textTheme.titleMedium),
                  ],
                ),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: classesMap.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final entry = classesMap.entries.elementAt(index);
              final errorClass = entry.key;
              final items = entry.value;
              final latest = items.first;

              return Card(
                margin: EdgeInsets.zero,
                clipBehavior: Clip.antiAlias,
                child: ExpansionTile(
                  tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  leading: CircleAvatar(
                    radius: 16,
                    child: Text('${items.length}', style: const TextStyle(fontSize: 12)),
                  ),
                  title: Text(
                    latest.shortErrorClass,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    errorClass != latest.shortErrorClass ? errorClass : latest.errorMessage,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Delete class group',
                        icon: const Icon(Icons.delete_outline, size: 20),
                        onPressed: () => deleteAction(items),
                      ),
                      const Icon(Icons.expand_more),
                    ],
                  ),
                  children: [
                    const Divider(height: 1),
                    ...items.map((item) {
                      final location = item.fileLocation;
                      final subtitleText = location.isNotEmpty
                          ? '$location\n${item.receivedAt}'
                          : item.receivedAt;

                      return ListTile(
                        dense: true,
                        contentPadding: const EdgeInsets.only(left: 20, right: 12),
                        title: Text(
                          item.errorMessage,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(subtitleText),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _openDetail(context, item),
                      );
                    }),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
