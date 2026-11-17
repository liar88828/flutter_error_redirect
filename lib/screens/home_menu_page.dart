import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_error_redirect/services/error_polling_service.dart';
import 'package:http/http.dart' as http;
import '../constants/api_routes.dart';
import '../models/api_config.dart';
import '../repositories/api_config_repository_provider.dart';
import 'api_simulator_page.dart';
import 'api_settings_dialog.dart';
import 'error_list_page.dart';
import 'firebase_debug_page.dart';


class HomeMenuPage extends StatefulWidget {
  const HomeMenuPage({super.key});

  @override
  State<HomeMenuPage> createState() => _HomeMenuPageState();
}

class _HomeMenuPageState extends State<HomeMenuPage> {
  late Future<List<ApiConfig>> configsFuture;
  final visibleTokens = <int>{};
  final testingConfigIds = <int>{};

  @override
  void initState() {
    super.initState();
    configsFuture = apiConfigRepository.getAll();
  }

  Future<void> _openErrorLogs(ApiConfig config) async {
    final id = config.id;
    if (id == null) return;
    await Navigator.push<void>(context, MaterialPageRoute<void>(builder: (_) => ErrorListPage(configId: id)));
  }

  Future<void> _openApiSimulator() async {
    await Navigator.push<void>(context, MaterialPageRoute<void>(builder: (_) => const ApiSimulatorPage()));
  }

  Future<void> _openFirebaseDebug() async {
    await Navigator.push<void>(context, MaterialPageRoute<void>(builder: (_) => const FirebaseDebugPage()));
  }

  Future<void> _editConfig([ApiConfig? config]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => ApiSettingsDialog(config: config),
    );
    if (saved == true && mounted) {
      setState(() {
        configsFuture = apiConfigRepository.getAll();
      });
    }
  }

  Future<void> _toggleActive(ApiConfig config) async {
    final id = config.id;
    if (id == null) return;
    try {
      if (config.isActive) {
        await apiConfigRepository.setInactive(id);
      } else {
        await apiConfigRepository.setActive(id);
      }
      if (mounted) {
        setState(() {
          configsFuture = apiConfigRepository.getAll();
        });
      }
    } catch (exception) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not update API status: $exception')));
      }
    }
  }

  Future<void> _deleteConfig(ApiConfig config) async {
    final id = config.id;
    if (id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete API configuration?'),
        content: Text('Delete “${config.name}”? This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await apiConfigRepository.delete(id);
      if (mounted) {
        setState(() {
          configsFuture = apiConfigRepository.getAll();
        });
      }
    } catch (exception) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Could not delete API configuration: $exception')));
      }
    }
  }

  Future<void> _testApiConnection(ApiConfig config) async {
    final id = config.id;
    if (id == null || testingConfigIds.contains(id)) return;

    setState(() {
      testingConfigIds.add(id);
    });
    final stopwatch = Stopwatch()..start();
    try {
      final response = await http.get(
        ApiRoutes.pingUri(config.apiUrl),
        headers: {
          'Accept': 'application/json',
          if (config.apiToken.trim().isNotEmpty) 'X-Api-Key': config.apiToken.trim(),
        },
      );
      stopwatch.stop();
      if (!mounted) return;
      final successful = response.statusCode >= 200 && response.statusCode < 300;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          icon: Icon(successful ? Icons.check_circle_outline : Icons.error_outline),
          title: Text(successful ? 'API connection successful' : 'API connection failed'),
          content: SelectableText(
            'GET ${ApiRoutes.pingUri(config.apiUrl)}\n'
            'Status: ${response.statusCode}${response.reasonPhrase == null ? '' : ' ${response.reasonPhrase}'}\n'
            'Time: ${stopwatch.elapsedMilliseconds} ms\n\n'
            'Response:\n${response.body.isEmpty ? '(empty response)' : response.body}',
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Close'))],
        ),
      );
    } catch (exception) {
      stopwatch.stop();
      if (mounted) {
        await showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            icon: const Icon(Icons.error_outline),
            title: const Text('API connection failed'),
            content: SelectableText('GET ${ApiRoutes.pingUri(config.apiUrl)}\n\n$exception'),
            actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Close'))],
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          testingConfigIds.remove(id);
        });
      }
    }
  }


  

  Widget _configCard(BuildContext context, ApiConfig config) {
    final tokenIsVisible = config.id != null && visibleTokens.contains(config.id);
    final tokenText = config.apiToken.isEmpty
        ? 'Not configured'
        : tokenIsVisible
        ? config.apiToken
        : List.filled(config.apiToken.length, '•').join();

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openErrorLogs(config),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: config.isActive ? 'Disable ${config.name}' : 'Enable ${config.name}',
                    onPressed: () => _toggleActive(config),
                    icon: Icon(
                      config.isActive ? Icons.check_circle : Icons.api_outlined,
                      color: config.isActive ? Theme.of(context).colorScheme.primary : null,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(config.name, style: Theme.of(context).textTheme.titleMedium)),

                  FilterChip(
                    label: Text(config.isActive ? 'Active' : 'Inactive'),
                    selected: config.isActive,
                    onSelected: (_) => _toggleActive(config),
                    visualDensity: VisualDensity.compact,
                  ),

                  IconButton(
                    tooltip: 'Edit API configuration',
                    onPressed: () => _editConfig(config),
                    icon: const Icon(Icons.edit_outlined),
                  ),
                  IconButton(
                    tooltip: 'Delete API configuration',
                    onPressed: () => _deleteConfig(config),
                    icon: const Icon(Icons.delete_outline),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
              const Divider(),
              Text('web_api', style: Theme.of(context).textTheme.labelMedium),
              const SizedBox(height: 4),
              SelectableText(config.apiUrl),
              const SizedBox(height: 12),
              Text('api_token', style: Theme.of(context).textTheme.labelMedium),
              Row(
                children: [
                  Expanded(child: SelectableText(tokenText)),
                  IconButton(
                    tooltip: tokenIsVisible ? 'Hide token' : 'Show token',
                    onPressed: config.apiToken.isEmpty || config.id == null
                        ? null
                        : () => setState(() {
                            if (tokenIsVisible) {
                              visibleTokens.remove(config.id);
                            } else {
                              visibleTokens.add(config.id!);
                            }
                          }),
                    icon: Icon(tokenIsVisible ? Icons.visibility_off : Icons.visibility),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton.icon(
                  onPressed: config.id != null && testingConfigIds.contains(config.id)
                      ? null
                      : () => _testApiConnection(config),
                  icon: config.id != null && testingConfigIds.contains(config.id)
                      ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.wifi_tethering),
                  label: Text(
                    config.id != null && testingConfigIds.contains(config.id)
                        ? 'Testing connection…'
                        : 'Test connection',
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text('Tap to view this API’s error logs', style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Error Redirect'),
      actions: [
        IconButton(
          tooltip: 'Firebase debug',
          onPressed: _openFirebaseDebug,
          icon: const Icon(Icons.notifications_active_outlined),
        ),
        IconButton(tooltip: 'API simulator', onPressed: _openApiSimulator, icon: const Icon(Icons.science_outlined)),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('API Configurations', style: Theme.of(context).textTheme.titleLarge),

        Row(
          children: [

            ElevatedButton(
              onPressed: () async {
                try {
                  await showRealNotif();
                  await pollErrors();
                } catch (e) {
                  debugPrint('Error triggering test: $e');
                }
              },
              child: const Text('Test Polling'),
            ),
            const SizedBox(width: 12),

            ElevatedButton(onPressed: showTapTestNotif, child: const Text('Tap test')),

            const SizedBox(width: 12),

            FilledButton.icon(
              onPressed: () => _editConfig(),
              icon: const Icon(Icons.add),
              label: const Text('Add API'),
            ),
          ],
        ),

        const SizedBox(height: 12),
        FutureBuilder<List<ApiConfig>>(
          future: configsFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Card(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                ),
              );
            }
            if (snapshot.hasError) {
              return Card(
                child: ListTile(
                  leading: const Icon(Icons.error_outline),
                  title: const Text('Could not load API configurations'),
                  subtitle: Text('${snapshot.error}'),
                  trailing: IconButton(
                    tooltip: 'Retry',
                    onPressed: () => setState(() {
                      configsFuture = apiConfigRepository.getAll();
                    }),
                    icon: const Icon(Icons.refresh),
                  ),
                ),
              );
            }

            final configs = snapshot.data ?? const <ApiConfig>[];
            if (configs.isEmpty) {
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      const Icon(Icons.api_outlined, size: 40),
                      const SizedBox(height: 8),
                      const Text('No API configurations saved yet.'),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: () => _editConfig(),
                        icon: const Icon(Icons.add),
                        label: const Text('Add API configuration'),
                      ),
                    ],
                  ),
                ),
              );
            }

            return Column(children: configs.map((config) => _configCard(context, config)).toList());
          },
        ),
      ],
    ),
  );
}
