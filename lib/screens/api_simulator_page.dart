import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../constants/api_routes.dart';
import '../models/api_config.dart';
import '../repositories/api_config_repository_provider.dart';

enum _SimulatorEndpoint { listLogs, latestId, newLogs, show }

class _ApiResponse {
  const _ApiResponse({required this.status, required this.statusText, required this.durationMs, required this.body});

  final int status;
  final String statusText;
  final int durationMs;
  final Object? body;
}

class ApiSimulatorPage extends StatefulWidget {
  const ApiSimulatorPage({super.key, this.configId});

  final int? configId;

  @override
  State<ApiSimulatorPage> createState() => _ApiSimulatorPageState();
}

class _ApiSimulatorPageState extends State<ApiSimulatorPage> {
  final apiKeyController = TextEditingController();
  final errorLogIdController = TextEditingController(text: '1');
  final afterIdController = TextEditingController(text: '0');
  List<ApiConfig> configs = [];
  int? selectedConfigId;
  _SimulatorEndpoint endpoint = _SimulatorEndpoint.listLogs;
  _ApiResponse? response;
  String? requestError;
  String? configError;
  bool loadingConfigs = true;
  bool processing = false;
  bool obscureApiKey = true;

  @override
  void initState() {
    super.initState();
    _loadConfigs();
  }

  @override
  void dispose() {
    apiKeyController.dispose();
    errorLogIdController.dispose();
    afterIdController.dispose();
    super.dispose();
  }

  Future<void> _loadConfigs() async {
    try {
      final loadedConfigs = await apiConfigRepository.getAll();
      ApiConfig? selected;
      for (final config in loadedConfigs) {
        if (config.id == widget.configId) {
          selected = config;
          break;
        }
      }
      selected ??= loadedConfigs.where((config) => config.isActive).firstOrNull;
      selected ??= loadedConfigs.firstOrNull;
      if (!mounted) return;
      setState(() {
        configs = loadedConfigs;
        selectedConfigId = selected?.id;
        apiKeyController.text = selected?.apiToken ?? '';
        loadingConfigs = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        configError = '$error';
        loadingConfigs = false;
      });
    }
  }

  ApiConfig? get _selectedConfig {
    for (final config in configs) {
      if (config.id == selectedConfigId) return config;
    }
    return configs.isEmpty ? null : configs.first;
  }

  Uri _requestUri(ApiConfig config) => switch (endpoint) {
    _SimulatorEndpoint.listLogs => ApiRoutes.buildUri(config.apiUrl, ApiRoutes.errorLogs),
    _SimulatorEndpoint.latestId => ApiRoutes.latestErrorLogIdUri(config.apiUrl),
    _SimulatorEndpoint.newLogs => ApiRoutes.newErrorLogsUri(
      config.apiUrl,
      afterId: int.tryParse(afterIdController.text.trim()) ?? 0,
    ),
    _SimulatorEndpoint.show => ApiRoutes.errorLogByIdUri(config.apiUrl, errorLogIdController.text.trim()),
  };

  Future<void> _sendRequest() async {
    if (processing) return;
    final config = _selectedConfig ?? ApiConfig.defaults;
    final uri = _requestUri(config);
    final stopwatch = Stopwatch()..start();
    setState(() {
      processing = true;
      response = null;
      requestError = null;
    });

    try {
      final result = await http.get(
        uri,
        headers: {
          'Accept': 'application/json',
          if (apiKeyController.text.trim().isNotEmpty) 'X-Api-Key': apiKeyController.text.trim(),
        },
      );
      final contentType = result.headers['content-type'] ?? '';
      Object? body = result.body;
      if (contentType.contains('application/json')) {
        try {
          body = jsonDecode(result.body);
        } on FormatException {
          body = result.body;
        }
      }
      stopwatch.stop();
      if (!mounted) return;
      setState(() {
        response = _ApiResponse(
          status: result.statusCode,
          statusText: result.reasonPhrase ?? '',
          durationMs: stopwatch.elapsedMilliseconds,
          body: body,
        );
      });
    } catch (error) {
      stopwatch.stop();
      if (mounted) {
        setState(() {
          requestError = '$error';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          processing = false;
        });
      }
    }
  }

  void _selectConfig(int? id) {
    ApiConfig? selected;
    for (final config in configs) {
      if (config.id == id) selected = config;
    }
    setState(() {
      selectedConfigId = id;
      apiKeyController.text = selected?.apiToken ?? '';
      response = null;
      requestError = null;
    });
  }

  Widget _buildRequestCard(BuildContext context) {
    final config = _selectedConfig ?? ApiConfig.defaults;
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.terminal, color: colorScheme.primary),
                const SizedBox(width: 10),
                Text('Configure request', style: Theme.of(context).textTheme.titleLarge),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Send a real GET request to the selected API and inspect its response.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 20),
            if (configs.length > 1) ...[
              DropdownButtonFormField<int>(
                key: ValueKey<int?>(selectedConfigId),
                initialValue: selectedConfigId,
                decoration: const InputDecoration(labelText: 'API configuration', border: OutlineInputBorder()),
                items: configs
                    .where((config) => config.id != null)
                    .map((config) => DropdownMenuItem<int>(value: config.id, child: Text(config.name)))
                    .toList(),
                onChanged: _selectConfig,
              ),
              const SizedBox(height: 16),
            ],
            DropdownButtonFormField<_SimulatorEndpoint>(
              initialValue: endpoint,
              decoration: const InputDecoration(labelText: 'Endpoint', border: OutlineInputBorder()),
              items: _SimulatorEndpoint.values
                  .map((value) => DropdownMenuItem<_SimulatorEndpoint>(value: value, child: Text(_labelFor(value))))
                  .toList(),
              onChanged: (value) {
                if (value == null) return;
                setState(() {
                  endpoint = value;
                  response = null;
                  requestError = null;
                });
              },
            ),
            if (endpoint == _SimulatorEndpoint.newLogs) ...[
              const SizedBox(height: 16),
              TextField(
                controller: afterIdController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'After error log ID', border: OutlineInputBorder()),
                onChanged: (_) => setState(() {}),
              ),
            ],
            if (endpoint == _SimulatorEndpoint.show) ...[
              const SizedBox(height: 16),
              TextField(
                controller: errorLogIdController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Error log ID', border: OutlineInputBorder()),
                onChanged: (_) => setState(() {}),
              ),
            ],
            const SizedBox(height: 16),
            TextField(
              controller: apiKeyController,
              obscureText: obscureApiKey,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                labelText: 'X-Api-Key header',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  tooltip: obscureApiKey ? 'Show API key' : 'Hide API key',
                  onPressed: () => setState(() {
                    obscureApiKey = !obscureApiKey;
                  }),
                  icon: Icon(obscureApiKey ? Icons.visibility : Icons.visibility_off),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Leave blank to inspect the API’s 401 response. The key stays on this device and is only sent with this request.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 18),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: colorScheme.outlineVariant),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('GET REQUEST', style: Theme.of(context).textTheme.labelSmall),
                  const SizedBox(height: 6),
                  SelectableText(
                    _requestUri(config).toString(),
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: processing ? null : _sendRequest,
                icon: processing
                    ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.play_arrow),
                label: Text(processing ? 'Sending request…' : 'Send request'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _labelFor(_SimulatorEndpoint value) => switch (value) {
    _SimulatorEndpoint.listLogs => 'List error logs',
    _SimulatorEndpoint.latestId => 'Get latest error log ID',
    _SimulatorEndpoint.newLogs => 'Get new logs after an ID',
    _SimulatorEndpoint.show => 'Get an error log by ID',
  };

  Widget _buildResponseCard(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final currentResponse = response;
    final success = currentResponse != null && currentResponse.status >= 200 && currentResponse.status < 300;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.data_object, color: colorScheme.primary),
                const SizedBox(width: 10),
                Text('Response', style: Theme.of(context).textTheme.titleLarge),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'The raw API response appears here after the request completes.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 20),
            if (requestError != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colorScheme.error.withValues(alpha: 0.25)),
                ),
                child: Text(requestError!, style: TextStyle(color: colorScheme.onErrorContainer)),
              )
            else if (currentResponse == null)
              Container(
                width: double.infinity,
                constraints: const BoxConstraints(minHeight: 220),
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  border: Border.all(color: colorScheme.outlineVariant, style: BorderStyle.solid),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.data_object, size: 36, color: colorScheme.primary),
                    const SizedBox(height: 12),
                    Text(
                      'Choose an endpoint and send a request to inspect its response.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              )
            else ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Chip(
                    avatar: Icon(
                      success ? Icons.check_circle : Icons.error,
                      size: 18,
                      color: success ? colorScheme.onPrimaryContainer : colorScheme.onErrorContainer,
                    ),
                    label: Text(
                      '${currentResponse.status}${currentResponse.statusText.isEmpty ? '' : ' ${currentResponse.statusText}'}',
                    ),
                    backgroundColor: success ? colorScheme.primaryContainer : colorScheme.errorContainer,
                  ),
                  Text(
                    '${currentResponse.durationMs} ms',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                constraints: const BoxConstraints(maxHeight: 440),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: SingleChildScrollView(
                  child: SelectableText(
                    currentResponse.body is String
                        ? currentResponse.body! as String
                        : const JsonEncoder.withIndent('  ').convert(currentResponse.body),
                    style: TextStyle(fontFamily: 'monospace', fontSize: 12, color: colorScheme.onSurface),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (loadingConfigs) {
      return Scaffold(
        appBar: AppBar(title: const Text('API simulator')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (configError != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('API simulator')),
        body: Center(child: Text('Could not load API configurations: $configError')),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('API simulator')),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final requestCard = _buildRequestCard(context);
          final responseCard = _buildResponseCard(context);
          final wide = constraints.maxWidth >= 1000;
          return SingleChildScrollView(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1440),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Chip(
                        avatar: Icon(Icons.monitor_heart_outlined, color: Theme.of(context).colorScheme.primary),
                        label: const Text('Error log API'),
                        side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
                      ),
                      const SizedBox(height: 12),
                      Text('API simulator', style: Theme.of(context).textTheme.headlineMedium),
                      const SizedBox(height: 8),
                      Text(
                        'Send a real GET request to the protected error log API and inspect its status, timing, and response.',
                        style: Theme.of(context).textTheme.bodyMedium
                            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: 24),
                      if (wide)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: requestCard),
                            const SizedBox(width: 20),
                            Expanded(child: responseCard),
                          ],
                        )
                      else ...[
                        requestCard,
                        const SizedBox(height: 16),
                        responseCard,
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
}
