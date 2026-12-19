import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;

import '../constants/api_routes.dart';
import '../models/api_config.dart';
import '../models/fcm_message_record.dart';
import '../repositories/api_config_repository_provider.dart';
import '../services/firebase_messaging_service.dart';
import '../widgets/error_app_list_card.dart';
import 'app_error_classes_page.dart';

class FirebaseDebugPage extends StatefulWidget {
  const FirebaseDebugPage({super.key});

  @override
  State<FirebaseDebugPage> createState() => _FirebaseDebugPageState();
}

class _FirebaseDebugPageState extends State<FirebaseDebugPage> {
  late final TextEditingController targetController;
  late final TextEditingController titleController;
  late final TextEditingController bodyController;
  late final TextEditingController dataController;

  bool targetIsTopic = false;
  bool refreshingToken = false;
  bool testingLaravel = false;
  String? laravelResult;
  String? payloadError;
  List<ApiConfig> apiConfigs = const <ApiConfig>[];
  ApiConfig? selectedApiConfig;

  @override
  void initState() {
    super.initState();
    _loadApiConfigs();
    targetController = TextEditingController(text: fcmTokenNotifier.value ?? defaultFcmTopic);
    if (fcmTokenNotifier.value == null || fcmTokenNotifier.value!.isEmpty) {
      targetIsTopic = true;
    }
    titleController = TextEditingController(text: '[Test] RuntimeException');
    bodyController = TextEditingController(text: 'Debug FCM message from Flutter');
    dataController = TextEditingController(
      text: const JsonEncoder.withIndent('  ').convert(<String, String>{
        'id': '1',
        'app': 'LaravelApp',
        'class': 'RuntimeException',
        'message': 'Debug FCM message from Flutter',
        'count': '1',
      }),
    );

    fcmTokenNotifier.addListener(_syncTokenIntoTarget);
  }

  Future<void> _loadApiConfigs() async {
    try {
      final configs = await apiConfigRepository.getAll();
      if (!mounted) return;
      setState(() {
        apiConfigs = configs;
        selectedApiConfig = configs.where((c) => c.isActive).firstOrNull ?? configs.firstOrNull;
      });
    } catch (_) {}
  }

  Map<String, String> _laravelHeaders(ApiConfig config) {
    final token = config.apiToken.trim();
    return <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      if (token.isNotEmpty) 'X-Api-Key': token,
      if (token.isNotEmpty) 'X-Error-Log-Key': token,
    };
  }

  Future<void> _checkLaravelFirebaseStatus() async {
    final config = selectedApiConfig;
    if (config == null) return;

    setState(() {
      testingLaravel = true;
      laravelResult = null;
    });

    final stopwatch = Stopwatch()..start();
    try {
      final uri = ApiRoutes.firebaseStatusUri(config.apiUrl);
      final response = await http.get(uri, headers: _laravelHeaders(config));
      stopwatch.stop();
      if (!mounted) return;
      setState(() {
        laravelResult =
            'GET $uri\n'
            'Status: ${response.statusCode} (${stopwatch.elapsedMilliseconds} ms)\n\n'
            '${response.body.isEmpty ? '(empty body)' : response.body}';
      });
    } catch (e) {
      stopwatch.stop();
      if (!mounted) return;
      setState(() {
        laravelResult = 'GET failed (${stopwatch.elapsedMilliseconds} ms): $e';
      });
    } finally {
      if (mounted) {
        setState(() => testingLaravel = false);
      }
    }
  }

  Future<void> _sendFcmViaLaravel() async {
    final config = selectedApiConfig;
    if (config == null) return;

    setState(() {
      testingLaravel = true;
      laravelResult = null;
    });

    final stopwatch = Stopwatch()..start();
    try {
      final uri = ApiRoutes.firebaseTestUri(config.apiUrl);
      final target = targetController.text.trim();
      final body = <String, dynamic>{
        if (targetIsTopic && target.isNotEmpty) 'topic': target,
        if (!targetIsTopic && target.isNotEmpty) 'token': target,
        'title': titleController.text.trim(),
        'message': bodyController.text.trim(),
      };
      final response = await http.post(uri, headers: _laravelHeaders(config), body: jsonEncode(body));
      stopwatch.stop();
      if (!mounted) return;
      setState(() {
        laravelResult =
            'POST $uri\n'
            'Status: ${response.statusCode} (${stopwatch.elapsedMilliseconds} ms)\n\n'
            '${response.body.isEmpty ? '(empty body)' : response.body}';
      });
    } catch (e) {
      stopwatch.stop();
      if (!mounted) return;
      setState(() {
        laravelResult = 'POST failed (${stopwatch.elapsedMilliseconds} ms): $e';
      });
    } finally {
      if (mounted) {
        setState(() => testingLaravel = false);
      }
    }
  }

  void _syncTokenIntoTarget() {
    final token = fcmTokenNotifier.value;
    if (!targetIsTopic && token != null && token.isNotEmpty && targetController.text.isEmpty) {
      targetController.text = token;
    }
  }

  @override
  void dispose() {
    fcmTokenNotifier.removeListener(_syncTokenIntoTarget);
    targetController.dispose();
    titleController.dispose();
    bodyController.dispose();
    dataController.dispose();
    super.dispose();
  }

  Future<void> _refreshToken() async {
    setState(() => refreshingToken = true);
    try {
      final token = await refreshFcmToken();
      if (!targetIsTopic && token != null && token.isNotEmpty) {
        targetController.text = token;
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(token == null ? 'Could not get FCM token (check status above)' : 'FCM token updated')),
      );
    } finally {
      if (mounted) {
        setState(() => refreshingToken = false);
      }
    }
  }

  Future<void> _copyToken(String token) async {
    await Clipboard.setData(ClipboardData(text: token));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('FCM token copied')));
  }

  Map<String, String> _parseDataMap() {
    final raw = dataController.text.trim();
    if (raw.isEmpty) return <String, String>{};
    final decoded = jsonDecode(raw);
    if (decoded is! Map) {
      throw const FormatException('Data must be a JSON object');
    }
    return decoded.map((key, value) => MapEntry(key.toString(), value?.toString() ?? ''));
  }

  Future<void> _simulateReceive() async {
    Map<String, String> dataMap;
    try {
      dataMap = _parseDataMap();
      setState(() => payloadError = null);
    } catch (e) {
      setState(() => payloadError = 'Invalid Data JSON: $e');
      return;
    }

    final simulated = RemoteMessage(
      messageId: 'local-sim-${DateTime.now().millisecondsSinceEpoch}',
      notification: RemoteNotification(title: titleController.text.trim(), body: bodyController.text.trim()),
      data: <String, String>{
        ...dataMap,
        // Keep simulated notifications from opening a remote ErrorDetailPage on tap.
        'id': '0',
      },
    );

    recordReceivedFcmMessage(simulated);
    await showLocalNotificationFromMessage(simulated);

    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Simulated FCM message received & notification shown')));
  }

  List<RemoteMessage>? _cachedRemoteMessages;
  List<FcmMessageRecord> _cachedRecords = const <FcmMessageRecord>[];

  List<FcmMessageRecord> _recordsFor(List<RemoteMessage> messages) {
    if (identical(_cachedRemoteMessages, messages)) {
      return _cachedRecords;
    }
    _cachedRemoteMessages = messages;
    _cachedRecords = messages.map(FcmMessageRecord.fromRemoteMessage).toList();
    return _cachedRecords;
  }

  List<FcmMessageRecord> _readReceivedRecords() => _recordsFor(receivedFcmMessagesNotifier.value);

  void _deleteReceivedRecords(List<FcmMessageRecord> targets) {
    final targetKeys = targets.map((t) => '${t.messageId}|${t.appName}|${t.errorClass}|${t.receivedAt}').toSet();
    receivedFcmMessagesNotifier.value = receivedFcmMessagesNotifier.value.where((msg) {
      final record = FcmMessageRecord.fromRemoteMessage(msg);
      final key = '${record.messageId}|${record.appName}|${record.errorClass}|${record.receivedAt}';
      return !targetKeys.contains(key);
    }).toList();
  }

  Future<void> _openSessionAppErrors(BuildContext context, String appName) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => AppErrorClassesPage(
          appName: appName,
          messagesListenable: receivedFcmMessagesNotifier,
          readMessages: _readReceivedRecords,
          onDeleteMessages: _deleteReceivedRecords,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Firebase Debug')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        RepaintBoundary(
          child: _FcmStatusCard(
            refreshingToken: refreshingToken,
            onRefreshToken: _refreshToken,
            onCopyToken: _copyToken,
          ),
        ),
        const SizedBox(height: 16),
        RepaintBoundary(
          child: _LaravelConnectionCard(
            apiConfigs: apiConfigs,
            selectedApiConfig: selectedApiConfig,
            testingLaravel: testingLaravel,
            laravelResult: laravelResult,
            onSelectConfig: (value) => setState(() => selectedApiConfig = value),
            onCheckStatus: _checkLaravelFirebaseStatus,
            onSendTest: _sendFcmViaLaravel,
          ),
        ),
        const SizedBox(height: 16),
        RepaintBoundary(
          child: _SimulationCard(
            targetIsTopic: targetIsTopic,
            targetController: targetController,
            titleController: titleController,
            bodyController: bodyController,
            dataController: dataController,
            payloadError: payloadError,
            onTargetTypeChanged: (isTopic) {
              setState(() {
                targetIsTopic = isTopic;
                targetController.text = isTopic ? defaultFcmTopic : (fcmTokenNotifier.value ?? '');
              });
            },
            onSimulate: _simulateReceive,
          ),
        ),
        const SizedBox(height: 16),
        RepaintBoundary(
          child: ValueListenableBuilder<List<RemoteMessage>>(
            valueListenable: receivedFcmMessagesNotifier,
            builder: (context, messages, _) => ErrorAppListCard(
              messages: _recordsFor(messages),
              title: 'Received FCM Messages',
              emptyText: 'No FCM messages received in this session yet.',
              onClear: () => receivedFcmMessagesNotifier.value = <RemoteMessage>[],
              onDeleteAppMessages: _deleteReceivedRecords,
              onTapApp: (appName) => _openSessionAppErrors(context, appName),
            ),
          ),
        ),
      ],
    ),
  );
}

class _FcmStatusCard extends StatelessWidget {
  const _FcmStatusCard({
    required this.refreshingToken,
    required this.onRefreshToken,
    required this.onCopyToken,
  });

  final bool refreshingToken;
  final VoidCallback onRefreshToken;
  final ValueChanged<String> onCopyToken;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('FCM Status & Device Token', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            ValueListenableBuilder<String>(
              valueListenable: fcmStatusNotifier,
              builder: (_, status, _) => Text('Status: $status'),
            ),
            const SizedBox(height: 8),
            ValueListenableBuilder<String?>(
              valueListenable: fcmTokenNotifier,
              builder: (_, token, _) {
                final hasToken = token != null && token.isNotEmpty;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Device Token:', style: theme.textTheme.labelMedium),
                    const SizedBox(height: 4),
                    SelectableText(hasToken ? token : 'Not registered yet'),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: refreshingToken ? null : onRefreshToken,
                          icon: refreshingToken
                              ? const SizedBox.square(
                                  dimension: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.refresh),
                          label: Text(refreshingToken ? 'Registering…' : 'Refresh Token'),
                        ),
                        if (hasToken)
                          OutlinedButton.icon(
                            onPressed: () => onCopyToken(token),
                            icon: const Icon(Icons.copy),
                            label: const Text('Copy Token'),
                          ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _LaravelConnectionCard extends StatelessWidget {
  const _LaravelConnectionCard({
    required this.apiConfigs,
    required this.selectedApiConfig,
    required this.testingLaravel,
    required this.laravelResult,
    required this.onSelectConfig,
    required this.onCheckStatus,
    required this.onSendTest,
  });

  final List<ApiConfig> apiConfigs;
  final ApiConfig? selectedApiConfig;
  final bool testingLaravel;
  final String? laravelResult;
  final ValueChanged<ApiConfig?> onSelectConfig;
  final VoidCallback onCheckStatus;
  final VoidCallback onSendTest;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Test Connection via Laravel API', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            if (apiConfigs.isEmpty)
              const Text('No saved API configurations found. Add one on the home screen first.')
            else ...[
              DropdownButtonFormField<ApiConfig>(
                initialValue: selectedApiConfig,
                decoration: const InputDecoration(
                  labelText: 'Laravel API Configuration',
                  border: OutlineInputBorder(),
                ),
                items: apiConfigs
                    .map((c) => DropdownMenuItem<ApiConfig>(value: c, child: Text('${c.name} (${c.apiUrl})')))
                    .toList(),
                onChanged: onSelectConfig,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: testingLaravel || selectedApiConfig == null ? null : onCheckStatus,
                    icon: const Icon(Icons.cloud_done_outlined),
                    label: const Text('GET Firebase Status'),
                  ),
                  FilledButton.icon(
                    onPressed: testingLaravel || selectedApiConfig == null ? null : onSendTest,
                    icon: testingLaravel
                        ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.send_to_mobile),
                    label: const Text('POST Send FCM via Laravel'),
                  ),
                ],
              ),
              if (laravelResult != null) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: SelectableText(laravelResult!),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _SimulationCard extends StatelessWidget {
  const _SimulationCard({
    required this.targetIsTopic,
    required this.targetController,
    required this.titleController,
    required this.bodyController,
    required this.dataController,
    required this.payloadError,
    required this.onTargetTypeChanged,
    required this.onSimulate,
  });

  final bool targetIsTopic;
  final TextEditingController targetController;
  final TextEditingController titleController;
  final TextEditingController bodyController;
  final TextEditingController dataController;
  final String? payloadError;
  final ValueChanged<bool> onTargetTypeChanged;
  final VoidCallback onSimulate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Message Payload & Local Simulation', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment<bool>(value: false, label: Text('Device Token'), icon: Icon(Icons.smartphone)),
                ButtonSegment<bool>(value: true, label: Text('Topic'), icon: Icon(Icons.tag)),
              ],
              selected: <bool>{targetIsTopic},
              onSelectionChanged: (selection) => onTargetTypeChanged(selection.first),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: targetController,
              decoration: InputDecoration(
                labelText: targetIsTopic ? 'Topic Name' : 'Device FCM Token',
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: titleController,
              decoration: const InputDecoration(labelText: 'Notification Title', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: bodyController,
              decoration: const InputDecoration(labelText: 'Notification Body', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: dataController,
              maxLines: 5,
              decoration: const InputDecoration(
                labelText: 'Data Payload (JSON for local simulation)',
                border: OutlineInputBorder(),
              ),
            ),
            if (payloadError != null) ...[
              const SizedBox(height: 8),
              Text(payloadError!, style: TextStyle(color: theme.colorScheme.error)),
            ],
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onSimulate,
              icon: const Icon(Icons.notifications_active_outlined),
              label: const Text('Simulate Receive'),
            ),
          ],
        ),
      ),
    );
  }
}
