import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../models/fcm_message_record.dart';
import '../services/firebase_messaging_service.dart';
import '../widgets/confirm_delete_dialog.dart';
import 'error_detail_page.dart';

class AppErrorClassesPage extends StatefulWidget {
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

  @override
  State<AppErrorClassesPage> createState() => _AppErrorClassesPageState();
}

class _AppErrorClassesPageState extends State<AppErrorClassesPage> {
  static const List<String> _logLevels = [
    'emergency',
    'alert',
    'critical',
    'error',
    'warning',
    'notice',
    'info',
    'debug',
  ];

  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  String? _selectedLevel;

  List<FcmMessageRecord>? _cachedMessages;
  Map<String, List<FcmMessageRecord>> _cachedClassesMap = const <String, List<FcmMessageRecord>>{};
  int _cachedTotalCount = 0;
  Map<String, int> _cachedLevelCounts = const <String, int>{};

  String? _cachedFilterQuery;
  String? _cachedFilterLevel;
  Map<String, List<FcmMessageRecord>>? _cachedFilterSource;
  List<MapEntry<String, List<FcmMessageRecord>>> _cachedFilteredEntries = const [];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _ensureGroupedCache(List<FcmMessageRecord> messages) {
    if (identical(_cachedMessages, messages)) {
      return;
    }
    _cachedMessages = messages;
    final groupedByApp = FcmMessageRecord.groupByAppAndClass(messages);
    _cachedClassesMap = groupedByApp[widget.appName] ?? const <String, List<FcmMessageRecord>>{};

    var total = 0;
    final counts = <String, int>{};
    for (final list in _cachedClassesMap.values) {
      total += list.length;
      for (final item in list) {
        final level = item.logLevel;
        if (level.isNotEmpty) {
          counts[level] = (counts[level] ?? 0) + 1;
        }
      }
    }
    _cachedTotalCount = total;
    _cachedLevelCounts = counts;
    _cachedFilterSource = null;
  }

  List<MapEntry<String, List<FcmMessageRecord>>> _getFilteredEntries(String normalizedQuery) {
    if (identical(_cachedFilterSource, _cachedClassesMap) &&
        _cachedFilterQuery == normalizedQuery &&
        _cachedFilterLevel == _selectedLevel) {
      return _cachedFilteredEntries;
    }

    _cachedFilterSource = _cachedClassesMap;
    _cachedFilterQuery = normalizedQuery;
    _cachedFilterLevel = _selectedLevel;

    final hasActiveFilter = normalizedQuery.isNotEmpty || _selectedLevel != null;
    if (!hasActiveFilter) {
      _cachedFilteredEntries = _cachedClassesMap.entries.toList();
      return _cachedFilteredEntries;
    }

    final result = <MapEntry<String, List<FcmMessageRecord>>>[];
    for (final entry in _cachedClassesMap.entries) {
      final matching = entry.value.where((item) => _matchesFilters(item, normalizedQuery)).toList();
      if (matching.isNotEmpty) {
        result.add(MapEntry(entry.key, matching));
      }
    }
    _cachedFilteredEntries = result;
    return _cachedFilteredEntries;
  }

  Future<void> _openDetail(BuildContext context, FcmMessageRecord item) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ErrorDetailPage(id: item.errorLogId ?? item.id ?? 0, initialRecord: item),
      ),
    );
  }

  bool _matchesQuery(FcmMessageRecord item, String normalizedQuery) {
    return item.errorClass.toLowerCase().contains(normalizedQuery) ||
        item.shortErrorClass.toLowerCase().contains(normalizedQuery) ||
        item.errorMessage.toLowerCase().contains(normalizedQuery) ||
        item.errorFile.toLowerCase().contains(normalizedQuery) ||
        item.errorLine.toLowerCase().contains(normalizedQuery) ||
        item.fileLocation.toLowerCase().contains(normalizedQuery) ||
        item.logLevel.contains(normalizedQuery);
  }

  bool _matchesFilters(FcmMessageRecord item, String normalizedQuery) {
    if (_selectedLevel != null && item.logLevel != _selectedLevel) {
      return false;
    }
    if (normalizedQuery.isNotEmpty && !_matchesQuery(item, normalizedQuery)) {
      return false;
    }
    return true;
  }

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _query = '';
      _selectedLevel = null;
    });
  }

  static Color _levelColor(ColorScheme colorScheme, String level) => switch (level) {
    'emergency' || 'alert' || 'critical' || 'error' => colorScheme.error,
    'warning' => Colors.orange.shade700,
    'notice' || 'info' => colorScheme.primary,
    _ => colorScheme.onSurfaceVariant,
  };

  @override
  Widget build(BuildContext context) {
    final listenable = widget.messagesListenable ?? savedFcmMessagesNotifier;
    final refreshAction = widget.onRefresh ?? (widget.messagesListenable == null ? loadSavedFcmMessages : null);
    final deleteAction = widget.onDeleteMessages ?? deleteSavedFcmMessages;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.appName),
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
          final messages = widget.readMessages?.call() ?? savedFcmMessagesNotifier.value;
          _ensureGroupedCache(messages);

          if (_cachedClassesMap.isEmpty) {
            return _EmptyClassesState(appName: widget.appName);
          }

          final normalizedQuery = _query.trim().toLowerCase();
          final filteredEntries = _getFilteredEntries(normalizedQuery);

          return Column(
            children: [
              _SearchAndFilterBar(
                controller: _searchController,
                query: _query,
                selectedLevel: _selectedLevel,
                totalCount: _cachedTotalCount,
                levelCounts: _cachedLevelCounts,
                logLevels: _logLevels,
                onQueryChanged: (value) => setState(() => _query = value),
                onClearSearch: () {
                  _searchController.clear();
                  setState(() => _query = '');
                },
                onSelectLevel: (level) => setState(() => _selectedLevel = level),
              ),
              Expanded(
                child: filteredEntries.isEmpty
                    ? _NoMatchingErrorsState(
                        query: _query,
                        normalizedQuery: normalizedQuery,
                        selectedLevel: _selectedLevel,
                        onClearFilters: _clearFilters,
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: filteredEntries.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final entry = filteredEntries[index];
                          final errorClass = entry.key;
                          final items = entry.value;
                          final latest = items.first;

                          return RepaintBoundary(
                            child: _ErrorClassGroupCard(
                              errorClass: errorClass,
                              items: items,
                              onDeleteGroup: () async {
                                final confirmed = await confirmErrorDelete(
                                  context,
                                  targetLabel: latest.shortErrorClass,
                                  count: items.length,
                                );
                                if (confirmed) await deleteAction(items);
                              },
                              onTapItem: (item) => _openDetail(context, item),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SearchAndFilterBar extends StatelessWidget {
  const _SearchAndFilterBar({
    required this.controller,
    required this.query,
    required this.selectedLevel,
    required this.totalCount,
    required this.levelCounts,
    required this.logLevels,
    required this.onQueryChanged,
    required this.onClearSearch,
    required this.onSelectLevel,
  });

  final TextEditingController controller;
  final String query;
  final String? selectedLevel;
  final int totalCount;
  final Map<String, int> levelCounts;
  final List<String> logLevels;
  final ValueChanged<String> onQueryChanged;
  final VoidCallback onClearSearch;
  final ValueChanged<String?> onSelectLevel;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
          child: TextField(
            controller: controller,
            onChanged: onQueryChanged,
            decoration: InputDecoration(
              hintText: 'Search class, message, file, or line…',
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: colorScheme.surfaceContainerLow,
              suffixIcon: query.isNotEmpty
                  ? IconButton(
                      tooltip: 'Clear search',
                      icon: const Icon(Icons.clear),
                      onPressed: onClearSearch,
                    )
                  : null,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: colorScheme.outlineVariant),
              ),
              isDense: true,
            ),
          ),
        ),
        SizedBox(
          height: 46,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            itemCount: logLevels.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text('All ($totalCount)'),
                    selected: selectedLevel == null,
                    onSelected: (_) => onSelectLevel(null),
                  ),
                );
              }
              final level = logLevels[index - 1];
              final count = levelCounts[level] ?? 0;
              final label = '${level[0].toUpperCase()}${level.substring(1)}${count > 0 ? ' ($count)' : ''}';
              final dotColor = _AppErrorClassesPageState._levelColor(colorScheme, level);

              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilterChip(
                  avatar: DecoratedBox(
                    decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
                    child: const SizedBox(width: 8, height: 8),
                  ),
                  label: Text(label),
                  selected: selectedLevel == level,
                  onSelected: (selected) => onSelectLevel(selected ? level : null),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _EmptyClassesState extends StatelessWidget {
  const _EmptyClassesState({required this.appName});

  final String appName;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.inbox_outlined, size: 48, color: theme.colorScheme.primary),
            const SizedBox(height: 12),
            Text('No errors for $appName', style: theme.textTheme.titleMedium),
          ],
        ),
      ),
    );
  }
}

class _NoMatchingErrorsState extends StatelessWidget {
  const _NoMatchingErrorsState({
    required this.query,
    required this.normalizedQuery,
    required this.selectedLevel,
    required this.onClearFilters,
  });

  final String query;
  final String normalizedQuery;
  final String? selectedLevel;
  final VoidCallback onClearFilters;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.search_off, size: 48, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(height: 12),
            Text(
              normalizedQuery.isNotEmpty
                  ? 'No matching errors for "$query"'
                  : 'No $selectedLevel errors found',
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: onClearFilters,
              child: const Text('Clear filters'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorClassGroupCard extends StatelessWidget {
  const _ErrorClassGroupCard({
    required this.errorClass,
    required this.items,
    required this.onDeleteGroup,
    required this.onTapItem,
  });

  final String errorClass;
  final List<FcmMessageRecord> items;
  final VoidCallback onDeleteGroup;
  final ValueChanged<FcmMessageRecord> onTapItem;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final latest = items.first;

    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        shape: const Border(),
        collapsedShape: const Border(),
        leading: CircleAvatar(
          radius: 17,
          backgroundColor: colorScheme.primaryContainer,
          foregroundColor: colorScheme.onPrimaryContainer,
          child: Text('${items.length}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
        ),
        title: Text(
          latest.shortErrorClass,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          errorClass != latest.shortErrorClass ? errorClass : latest.errorMessage,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Delete class group',
              icon: const Icon(Icons.delete_outline, size: 20),
              onPressed: onDeleteGroup,
            ),
            const Icon(Icons.expand_more),
          ],
        ),
        children: [
          const Divider(height: 1),
          ...items.map(
            (item) => _ErrorClassItemTile(
              item: item,
              onTap: () => onTapItem(item),
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorClassItemTile extends StatelessWidget {
  const _ErrorClassItemTile({
    required this.item,
    required this.onTap,
  });

  final FcmMessageRecord item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final location = item.fileLocation;
    final subtitleText = location.isNotEmpty ? '$location\n${item.receivedAt}' : item.receivedAt;
    final level = item.logLevel;

    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.only(left: 16, right: 12, top: 2, bottom: 2),
      title: Row(
        children: [
          if (level.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(
                color: _AppErrorClassesPageState._levelColor(colorScheme, level).withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                level.toUpperCase(),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: _AppErrorClassesPageState._levelColor(colorScheme, level),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
          Expanded(
            child: Text(
              item.errorMessage,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(subtitleText, style: theme.textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant)),
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}
