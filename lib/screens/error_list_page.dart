import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../constants/api_routes.dart';
import '../models/api_config.dart';
import '../models/error_log.dart';
import '../repositories/api_config_repository_provider.dart';
import 'api_simulator_page.dart';
import 'error_detail_page.dart';

Map<String, String> _apiHeaders(ApiConfig config) => {'X-Api-Key': config.apiToken, 'Accept': 'application/json'};

Future<ApiConfig> _resolveApiConfig(int? id) async {
  if (id == null) return apiConfigRepository.load();
  final config = await apiConfigRepository.getById(id);
  if (config == null) throw StateError('API configuration $id not found');
  return config;
}

String _shortClass(dynamic value) => value.toString().split('\\').last;

class ErrorListPage extends StatefulWidget {
  const ErrorListPage({super.key, this.configId});

  final int? configId;

  @override
  State<ErrorListPage> createState() => _ErrorListPageState();
}

class _ErrorListPageState extends State<ErrorListPage> {
  final logs = <ErrorLog>[];
  final scroll = ScrollController();
  int page = 1;
  bool loading = false;
  bool hasMore = true;
  String? loadError;
  final resolvedLogIds = <int>{};
  final activeLogActions = <int>{};

  @override
  void initState() {
    super.initState();
    load();
    scroll.addListener(() {
      if (scroll.position.pixels >= scroll.position.maxScrollExtent - 200) {
        load();
      }
    });
  }

  Future<void> load({bool refresh = false}) async {
    if (loading || (!hasMore && !refresh)) return;
    if (refresh) {
      page = 1;
      hasMore = true;
      logs.clear();
      resolvedLogIds.clear();
    }
    setState(() {
      loading = true;
      loadError = null;
    });
    try {
      final config = await _resolveApiConfig(widget.configId);
      final response = await http.get(ApiRoutes.errorLogsUri(config.apiUrl, page: page), headers: _apiHeaders(config));
      if (response.statusCode != 200) {
        throw Exception('HTTP ${response.statusCode}');
      }
      final result = jsonDecode(response.body) as Map<String, dynamic>;
      for (final item in result['data'] as List<dynamic>) {
        final json = Map<String, dynamic>.from(item as Map);
        final log = ErrorLog.fromJson(json);
        logs.add(log);
        if (json['resolved_at'] != null) {
          resolvedLogIds.add(log.id);
        } else {
          resolvedLogIds.remove(log.id);
        }
      }
      hasMore = result['next_page_url'] != null;
      page++;
    } catch (error) {
      loadError = '$error';
    } finally {
      if (mounted) {
        setState(() {
          loading = false;
        });
      }
    }
  }

  Future<void> _toggleResolvedLog(ErrorLog log) async {
    if (activeLogActions.contains(log.id)) return;

    final wasResolved = resolvedLogIds.contains(log.id);
    final resolved = !wasResolved;

    setState(() => activeLogActions.add(log.id));

    try {
      final config = await _resolveApiConfig(widget.configId);
      final uri = ApiRoutes.resolveErrorLogUri(config.apiUrl, log.id);

      debugPrint('[ErrorLog] Toggle #${log.id}');
      debugPrint('[ErrorLog] wasResolved=$wasResolved');
      debugPrint('[ErrorLog] requested resolved=$resolved');
      debugPrint('[ErrorLog] PATCH $uri');

      final response = await http.patch(
        uri,
        headers: {..._apiHeaders(config), 'Content-Type': 'application/json', 'Accept': 'application/json'},
        body: jsonEncode({'resolved': resolved}),
      );

      debugPrint('[ErrorLog] Response status: ${response.statusCode}');
      debugPrint('[ErrorLog] Response body: ${response.body}');

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('HTTP ${response.statusCode}: ${response.body}');
      }

      final data = jsonDecode(response.body);

      // Support both:
      // { "resolved_at": "..." }
      // and:
      // { "data": { "resolved_at": "..." } }
      final errorLogData = data is Map<String, dynamic>
          ? (data['data'] is Map<String, dynamic> ? data['data'] as Map<String, dynamic> : data)
          : null;

      final resolvedAt = errorLogData?['resolved_at'];

      final isResolved = resolvedAt != null;

      debugPrint('[ErrorLog] API resolved_at=$resolvedAt');
      debugPrint('[ErrorLog] API isResolved=$isResolved');

      if (!mounted) return;

      setState(() {
        if (isResolved) {
          resolvedLogIds.add(log.id);
        } else {
          resolvedLogIds.remove(log.id);
        }
      });

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(isResolved ? 'Error marked as resolved' : 'Error marked as unresolved')));
    } catch (error, stackTrace) {
      debugPrint('[ErrorLog] Failed to update #${log.id}: $error');
      debugPrint('[ErrorLog] $stackTrace');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not update error status: $error')));
    } finally {
      if (mounted) {
        setState(() => activeLogActions.remove(log.id));
      }
    }
  }

  Future<void> _deleteLog(ErrorLog log) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete error log?'),
        content: Text('Error #${log.id} will be permanently deleted.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton.tonal(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true || !mounted || activeLogActions.contains(log.id)) return;

    setState(() => activeLogActions.add(log.id));
    try {
      final config = await _resolveApiConfig(widget.configId);
      final response = await http.delete(
        ApiRoutes.deleteErrorLogUri(config.apiUrl, log.id),
        headers: _apiHeaders(config),
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('HTTP ${response.statusCode}');
      }
      if (!mounted) return;
      setState(() {
        logs.removeWhere((entry) => entry.id == log.id);
        resolvedLogIds.remove(log.id);
      });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Error log deleted')));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not delete error: $error')));
      }
    } finally {
      if (mounted) setState(() => activeLogActions.remove(log.id));
    }
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  Widget _buildHeader(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: colors.primaryContainer, borderRadius: BorderRadius.circular(18)),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: colors.onPrimaryContainer.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(Icons.warning_amber_rounded, color: colors.onPrimaryContainer),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Error activity',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(color: colors.onPrimaryContainer),
                ),
                const SizedBox(height: 4),
                Text(
                  'Scroll or load more · tap an entry for details',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: colors.onPrimaryContainer.withValues(alpha: 0.78)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Chip(
            label: Text('${logs.length} loaded'),
            visualDensity: VisualDensity.compact,
            backgroundColor: colors.surface.withValues(alpha: 0.75),
          ),
        ],
      ),
    );
  }

  Widget _buildLogCard(BuildContext context, ErrorLog log) {
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isResolved = resolvedLogIds.contains(log.id);
    final tone = isResolved ? Colors.green : Colors.red;
    final cardColor = Color.alphaBlend(tone.withValues(alpha: isDark ? 0.25 : 0.10), colors.surfaceContainerLow);
    final labelColor = isDark ? tone.shade200 : tone.shade800;
    final app = log.app?.trim() ?? '';
    final message = log.message.trim();
    final actionInProgress = activeLogActions.contains(log.id);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: cardColor,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => ErrorDetailPage(id: log.id, configId: widget.configId),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                backgroundColor: isDark ? tone.shade900 : tone.shade100,
                foregroundColor: labelColor,
                child: Icon(isResolved ? Icons.check_circle_outline : Icons.bug_report_outlined),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _shortClass(log.className),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isResolved ? 'Resolved' : 'Unresolved',
                      style: Theme.of(context).textTheme.labelMedium
                          ?.copyWith(color: labelColor, fontWeight: FontWeight.w600),
                    ),
                    if (app.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(app, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: colors.primary)),
                    ],
                    if (message.isNotEmpty) ...[
                      const SizedBox(height: 7),
                      Text(message, maxLines: 2, overflow: TextOverflow.ellipsis),
                    ],
                    const SizedBox(height: 9),
                    Row(
                      children: [
                        Icon(Icons.schedule, size: 14, color: colors.onSurfaceVariant),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            log.createdAt,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '#${log.id}',
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Tooltip(
                message: 'Recorded ${log.count} ${log.count == 1 ? 'time' : 'times'}',
                child: Chip(
                  label: Text('${log.count}'),
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                ),
              ),
              const SizedBox(width: 2),
              if (actionInProgress)
                const SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2))
              else
                PopupMenuButton<String>(
                  tooltip: 'Error log actions',
                  onSelected: (action) {
                    if (action == 'toggle-resolved') _toggleResolvedLog(log);
                    if (action == 'delete') _deleteLog(log);
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: 'toggle-resolved',
                      child: Row(
                        children: [
                          Icon(
                            isResolved ? Icons.undo_outlined : Icons.check_circle_outline,
                            color: isResolved ? colors.onSurfaceVariant : Colors.green.shade700,
                          ),
                          const SizedBox(width: 10),
                          Text(isResolved ? 'Mark unresolved' : 'Mark resolved'),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(Icons.delete_outline, color: Colors.red),
                          SizedBox(width: 10),
                          Text('Delete'),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFooter(BuildContext context) {
    if (loadError != null && logs.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            children: [
              Icon(Icons.cloud_off_outlined, size: 40, color: Theme.of(context).colorScheme.error),
              const SizedBox(height: 10),
              Text('Could not load error logs', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 6),
              Text(loadError!, textAlign: TextAlign.center),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: () => load(refresh: true),
                icon: const Icon(Icons.refresh),
                label: const Text('Try again'),
              ),
            ],
          ),
        ),
      );
    }
    if (loadError != null) {
      return Card(
        child: ListTile(
          leading: const Icon(Icons.warning_amber_outlined),
          title: const Text('Could not load more logs'),
          subtitle: Text(loadError!),
          trailing: IconButton(tooltip: 'Retry', onPressed: () => load(), icon: const Icon(Icons.refresh)),
        ),
      );
    }
    if (loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (logs.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            children: [
              Icon(Icons.inbox_outlined, size: 44, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 10),
              Text('No error logs yet', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 6),
              Text(
                'When an error is recorded by this API, it will appear here.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      );
    }
    if (!hasMore) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 18),
        child: Center(child: Text('You’re all caught up', style: Theme.of(context).textTheme.bodySmall)),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Center(
        child: OutlinedButton.icon(
          onPressed: loading ? null : () => load(),
          icon: const Icon(Icons.expand_more),
          label: Text('Load page $page'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Error logs'),
      actions: [
        IconButton(
          tooltip: 'API simulator',
          icon: const Icon(Icons.science_outlined),
          onPressed: () => Navigator.push<void>(
            context,
            MaterialPageRoute<void>(builder: (_) => ApiSimulatorPage(configId: widget.configId)),
          ),
        ),
        IconButton(
          tooltip: 'Back to API configurations',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
      ],
    ),
    body: RefreshIndicator(
      onRefresh: () => load(refresh: true),
      child: ListView.builder(
        controller: scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        itemCount: logs.length + 2,
        itemBuilder: (context, index) {
          if (index == 0) {
            return KeyedSubtree(key: const ValueKey('error-log-header'), child: _buildHeader(context));
          }

          if (index == logs.length + 1) {
            return KeyedSubtree(key: const ValueKey('error-log-footer'), child: _buildFooter(context));
          }

          final log = logs[index - 1];

          return KeyedSubtree(key: ValueKey('error-log-${log.id}'), child: _buildLogCard(context, log));
        },
      ),
    ),
  );
}
