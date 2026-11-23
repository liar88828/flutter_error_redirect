import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;

import '../constants/api_routes.dart';
import '../models/api_config.dart';
import '../models/error_log.dart';
import '../repositories/api_config_repository_provider.dart';

Map<String, String> _apiHeaders(ApiConfig config) => {'X-Api-Key': config.apiToken, 'Accept': 'application/json'};

Future<ApiConfig> _resolveApiConfig(int? id) async {
  if (id == null) return apiConfigRepository.load();
  final config = await apiConfigRepository.getById(id);
  if (config == null) throw StateError('API configuration $id not found');
  return config;
}

String _shortClass(dynamic value) => value.toString().split('\\').last;

class ErrorDetailPage extends StatefulWidget {
  const ErrorDetailPage({super.key, required this.id, this.configId});

  final int id;
  final int? configId;

  @override
  State<ErrorDetailPage> createState() => _ErrorDetailPageState();
}

class _ErrorDetailPageState extends State<ErrorDetailPage> {
  late Future<ErrorLog> detailFuture;

  @override
  void initState() {
    super.initState();
    detailFuture = _fetch();
  }

  Future<ErrorLog> _fetch() async {
    final config = await _resolveApiConfig(widget.configId);
    final uri = ApiRoutes.errorLogByIdUri(config.apiUrl, widget.id);
    final response = await http.get(uri, headers: _apiHeaders(config));
    if (response.statusCode != 200) throw Exception('HTTP ${response.statusCode}');
    final trimmed = response.body.trimLeft();
    if (trimmed.startsWith('<')) {
      throw FormatException('Expected JSON from $uri, but received HTML. Check your API Base URL.');
    }
    return ErrorLog.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  String _formatValue(Object? value) {
    if (value == null || value.toString().isEmpty) return 'Not provided';
    if (value is Map || value is List) return const JsonEncoder.withIndent('  ').convert(value);
    return value.toString();
  }

  Widget _buildInfoGrid(BuildContext context, ErrorLog log) {
    final values = <(IconData, String, Object?)>[
      (Icons.insert_drive_file_outlined, 'Location', '${log.file}:${log.line}'),
      (Icons.call_made, 'Method / URL', '${log.method ?? '—'} ${log.url ?? ''}'.trim()),
      (Icons.person_outline, 'User', log.user?.name ?? log.userId),
      (Icons.language, 'IP address', log.ip),
      (Icons.schedule, 'Created', log.createdAt),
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
                  child: Card(
                    margin: EdgeInsets.zero,
                    child: ListTile(
                      leading: Icon(entry.$1, color: Theme.of(context).colorScheme.primary),
                      title: Text(entry.$2, style: Theme.of(context).textTheme.labelMedium),
                      subtitle: SelectableText(_formatValue(entry.$3)),
                    ),
                  ),
                ),
              )
              .toList(),
        );
      },
    );
  }

  Widget _buildSection(BuildContext context, String title, IconData icon, Object? value) {
    final text = _formatValue(value);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 8),
                Text(title, style: Theme.of(context).textTheme.titleMedium),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: SelectableText(text, style: const TextStyle(fontFamily: 'monospace', fontSize: 12, height: 1.5)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('Error #${widget.id}')),
    body: FutureBuilder<ErrorLog>(
      future: detailFuture,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.cloud_off_outlined, size: 44, color: Theme.of(context).colorScheme.error),
                  const SizedBox(height: 12),
                  Text('Could not load error details', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 6),
                  Text('${snapshot.error}', textAlign: TextAlign.center),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: () {
                      setState(() {
                        detailFuture = _fetch();
                      });
                    },
                    icon: const Icon(Icons.refresh),
                    label: const Text('Try again'),
                  ),
                ],
              ),
            ),
          );
        }
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

        final log = snapshot.data!;
        return SingleChildScrollView(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1100),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Card(
                      color: Theme.of(context).colorScheme.errorContainer,
                      child: Padding(
                        padding: const EdgeInsets.all(22),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.error_outline, color: Theme.of(context).colorScheme.onErrorContainer),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: SelectableText(
                                    _shortClass(log.className),
                                    style: Theme.of(context).textTheme.titleLarge
                                        ?.copyWith(color: Theme.of(context).colorScheme.onErrorContainer),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            SelectableText(
                              log.message,
                              style: Theme.of(context).textTheme.bodyLarge
                                  ?.copyWith(color: Theme.of(context).colorScheme.onErrorContainer),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildInfoGrid(context, log),
                    if (log.context != null) ...[
                      const SizedBox(height: 16),
                      _buildSection(context, 'Context', Icons.data_object, log.context),
                    ],
                    if (log.trace.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      _buildSection(context, 'Stack trace', Icons.code, log.trace),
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
