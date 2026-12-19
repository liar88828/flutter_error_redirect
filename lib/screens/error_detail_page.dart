import 'dart:convert';
import 'dart:isolate';

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../constants/api_routes.dart';
import '../models/api_config.dart';
import '../models/error_log.dart';
import '../models/fcm_message_record.dart';
import '../repositories/api_config_repository_provider.dart';

Map<String, String> _apiHeaders(ApiConfig config) => {
  'X-Error-Log-Key': config.apiToken,
  'X-Api-Key': config.apiToken,
  'Accept': 'application/json',
};

Future<ApiConfig> _resolveApiConfig(int? id) async {
  if (id == null) return apiConfigRepository.load();
  final config = await apiConfigRepository.getById(id);
  if (config == null) throw StateError('API configuration $id not found');
  return config;
}

String _shortClass(dynamic value) => value.toString().split('\\').last;

String _formatValue(Object? value) {
  if (value == null || value.toString().isEmpty) return 'Not provided';
  if (value is Map || value is List) return const JsonEncoder.withIndent('  ').convert(value);
  return value.toString();
}

typedef _DetailResult = ({ErrorLog log, String? fallbackNote, String? formattedContext});

class ErrorDetailPage extends StatefulWidget {
  const ErrorDetailPage({super.key, required this.id, this.configId, this.initialRecord});

  final int id;
  final int? configId;
  final FcmMessageRecord? initialRecord;

  @override
  State<ErrorDetailPage> createState() => _ErrorDetailPageState();
}

class _ErrorDetailPageState extends State<ErrorDetailPage> {
  late Future<_DetailResult> detailFuture;

  @override
  void initState() {
    super.initState();
    detailFuture = _fetch();
  }

  Future<_DetailResult> _buildFromRecord(FcmMessageRecord record, {String? fallbackNote}) async {
    final log = record.toErrorLog();
    final formattedContext = log.context == null ? null : await Isolate.run(() => _formatValue(log.context));
    return (log: log, fallbackNote: fallbackNote, formattedContext: formattedContext);
  }

  Future<_DetailResult> _fetch() async {
    if (widget.id <= 0 && widget.initialRecord != null) {
      return _buildFromRecord(widget.initialRecord!);
    }

    try {
      final config = await _resolveApiConfig(widget.configId);
      final uri = ApiRoutes.errorLogByIdUri(config.apiUrl, widget.id);
      final response = await http.get(uri, headers: _apiHeaders(config));
      if (response.statusCode != 200) throw Exception('HTTP ${response.statusCode}');
      final trimmed = response.body.trimLeft();
      if (trimmed.startsWith('<')) {
        throw FormatException('Expected JSON from $uri, but received HTML. Check your API Base URL.');
      }

      final body = response.body;
      return await Isolate.run(() {
        final log = ErrorLog.fromJson(jsonDecode(body) as Map<String, dynamic>);
        final formattedContext = log.context == null ? null : _formatValue(log.context);
        return (log: log, fallbackNote: null, formattedContext: formattedContext);
      });
    } catch (error) {
      if (widget.initialRecord != null) {
        return _buildFromRecord(
          widget.initialRecord!,
          fallbackNote: 'Showing notification payload (full API record unavailable: $error)',
        );
      }
      rethrow;
    }
  }

  void _retry() {
    setState(() {
      detailFuture = _fetch();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('Error #${widget.id}')),
    body: FutureBuilder<_DetailResult>(
      future: detailFuture,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _ErrorDetailLoadFailure(error: snapshot.error, onRetry: _retry);
        }
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

        final result = snapshot.data!;
        final log = result.log;
        final fallbackNote = result.fallbackNote;

        return SingleChildScrollView(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1100),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (fallbackNote != null) ...[
                      Card(
                        color: Theme.of(context).colorScheme.surfaceContainerHighest,
                        child: ListTile(
                          leading: const Icon(Icons.info_outline),
                          title: Text(fallbackNote),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    _ErrorDetailHeaderCard(log: log),
                    const SizedBox(height: 16),
                    _ErrorInfoGrid(log: log),
                    const SizedBox(height: 16),
                    _DetailCodeSection(title: 'Message', icon: Icons.message_outlined, text: _formatValue(log.message)),
                    if (result.formattedContext != null) ...[
                      const SizedBox(height: 16),
                      _DetailCodeSection(
                        title: 'Context',
                        icon: Icons.data_object,
                        text: result.formattedContext!,
                      ),
                    ],
                    if (log.trace.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      _DetailCodeSection(title: 'Stack trace', icon: Icons.code, text: _formatValue(log.trace)),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}

class _ErrorDetailLoadFailure extends StatelessWidget {
  const _ErrorDetailLoadFailure({required this.error, required this.onRetry});

  final Object? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_outlined, size: 44, color: theme.colorScheme.error),
            const SizedBox(height: 12),
            Text('Could not load error details', style: theme.textTheme.titleMedium),
            const SizedBox(height: 6),
            Text('$error', textAlign: TextAlign.center),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorDetailHeaderCard extends StatelessWidget {
  const _ErrorDetailHeaderCard({required this.log});

  final ErrorLog log;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      color: colorScheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.error_outline, color: colorScheme.onErrorContainer),
                const SizedBox(width: 10),
                Expanded(
                  child: SelectableText(
                    _shortClass(log.className),
                    style: theme.textTheme.titleLarge?.copyWith(color: colorScheme.onErrorContainer),
                  ),
                ),
                if (log.app != null && log.app!.isNotEmpty)
                  Chip(label: Text(log.app!), visualDensity: VisualDensity.compact),
              ],
            ),
            const SizedBox(height: 12),
            SelectableText(
              log.message,
              style: theme.textTheme.bodyLarge?.copyWith(color: colorScheme.onErrorContainer),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorInfoGrid extends StatelessWidget {
  const _ErrorInfoGrid({required this.log});

  final ErrorLog log;

  @override
  Widget build(BuildContext context) {
    final methodUrl = '${log.method ?? ''} ${log.url ?? ''}'.trim();
    final values = <(IconData, String, Object?)>[
      (Icons.tag, 'ID', '#${log.id}'),
      (Icons.apps_outlined, 'App', log.app),
      (Icons.bug_report_outlined, 'Class', log.className),
      (Icons.insert_drive_file_outlined, 'File & Line', '${log.file}:${log.line}'),
      (Icons.fingerprint, 'Deduplication Key', log.deduplicationKey),
      (Icons.repeat, 'Count', '${log.count}'),
      (Icons.call_made, 'Method / URL', methodUrl.isEmpty ? null : methodUrl),
      (Icons.person_outline, 'User ID', log.user?.name ?? log.userId),
      (Icons.language, 'IP Address', log.ip),
      (Icons.check_circle_outline, 'Resolved At', log.resolvedAt ?? 'Unresolved'),
      (Icons.schedule, 'Created At', log.createdAt),
      (Icons.update, 'Updated At', log.updatedAt),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final itemWidth = constraints.maxWidth >= 720 ? (constraints.maxWidth - 12) / 2 : constraints.maxWidth;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: values
              .map(
                (entry) => SizedBox(
                  width: itemWidth,
                  child: _ErrorInfoCard(icon: entry.$1, label: entry.$2, value: _formatValue(entry.$3)),
                ),
              )
              .toList(),
        );
      },
    );
  }
}

class _ErrorInfoCard extends StatelessWidget {
  const _ErrorInfoCard({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        leading: Icon(icon, color: theme.colorScheme.primary),
        title: Text(label, style: theme.textTheme.labelMedium),
        subtitle: SelectableText(value),
      ),
    );
  }
}

class _DetailCodeSection extends StatelessWidget {
  const _DetailCodeSection({required this.title, required this.icon, required this.text});

  final String title;
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return RepaintBoundary(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, color: theme.colorScheme.primary),
                  const SizedBox(width: 8),
                  Text(title, style: theme.textTheme.titleMedium),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: SelectableText(
                  text,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12, height: 1.5),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
