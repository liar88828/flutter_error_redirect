import 'package:material_ui/material_ui.dart';

import '../models/fcm_message_record.dart';
import 'confirm_delete_dialog.dart';

class ErrorAppListCard extends StatefulWidget {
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
  State<ErrorAppListCard> createState() => _ErrorAppListCardState();
}

class _ErrorAppListCardState extends State<ErrorAppListCard> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final groupedByApp = FcmMessageRecord.groupByAppAndClass(widget.messages);
    final normalizedQuery = _query.trim().toLowerCase();
    final filteredApps = normalizedQuery.isEmpty
        ? groupedByApp.entries.toList()
        : groupedByApp.entries.where((appEntry) {
            if (appEntry.key.toLowerCase().contains(normalizedQuery)) return true;
            return appEntry.value.values
                .expand((list) => list)
                .any(
                  (item) =>
                      item.errorClass.toLowerCase().contains(normalizedQuery) ||
                      item.errorMessage.toLowerCase().contains(normalizedQuery),
                );
          }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${widget.title} (${widget.messages.length})',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            if (widget.onRefresh != null)
              IconButton(
                tooltip: 'Refresh',
                onPressed: widget.onRefresh,
                icon: const Icon(Icons.refresh),
              ),
            if (widget.onClear != null && widget.messages.isNotEmpty)
              TextButton.icon(
                onPressed: () async {
                  final confirmed = await confirmErrorDelete(
                    context,
                    targetLabel: widget.title,
                    count: widget.messages.length,
                  );
                  if (confirmed) widget.onClear!();
                },
                icon: const Icon(Icons.clear_all),
                label: const Text('Clear'),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (groupedByApp.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(widget.emptyText),
          )
        else ...[
          TextField(
            controller: _searchController,
            onChanged: (value) => setState(() => _query = value),
            decoration: InputDecoration(
              hintText: 'Search app, class, or message…',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _query.isNotEmpty
                  ? IconButton(
                      tooltip: 'Clear search',
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _query = '');
                      },
                    )
                  : null,
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 12),
          if (filteredApps.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Column(
                  children: [
                    Text('No matching apps for "$_query"'),
                    const SizedBox(height: 6),
                    TextButton(
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _query = '');
                      },
                      child: const Text('Clear search'),
                    ),
                  ],
                ),
              ),
            )
          else
            ...filteredApps.map((appEntry) {
              final appName = appEntry.key;
              final classesMap = appEntry.value;
              final appItems = classesMap.values.expand((list) => list).toList();

              return _ErrorAppListItem(
                appName: appName,
                classCount: classesMap.length,
                appItems: appItems,
                onTap: () => widget.onTapApp(appName),
                onDelete: widget.onDeleteAppMessages == null
                    ? null
                    : () async {
                        final confirmed = await confirmErrorDelete(
                          context,
                          targetLabel: appName,
                          count: appItems.length,
                        );
                        if (confirmed) widget.onDeleteAppMessages!(appItems);
                      },
              );
            }),
        ],
      ],
    );
  }
}

class _ErrorAppListItem extends StatelessWidget {
  const _ErrorAppListItem({
    required this.appName,
    required this.classCount,
    required this.appItems,
    required this.onTap,
    this.onDelete,
  });

  final String appName;
  final int classCount;
  final List<FcmMessageRecord> appItems;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        border: Border.all(color: colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(12),
      ),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        leading: Icon(Icons.apps, color: colorScheme.primary),
        title: Text(
          appName,
          style: theme.textTheme.titleSmall?.copyWith(
            color: colorScheme.primary,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          '$classCount ${classCount == 1 ? 'class' : 'classes'} · '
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
            if (onDelete != null)
              IconButton(
                tooltip: 'Delete app messages',
                icon: const Icon(Icons.delete_outline, size: 20),
                onPressed: onDelete,
              ),
            const Icon(Icons.chevron_right),
          ],
        ),
        onTap: onTap,
      ),
    );
  }
}
