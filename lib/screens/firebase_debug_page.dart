import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../constants/api_routes.dart';
import '../firebase_options.dart';
import '../models/api_config.dart';
import '../repositories/api_config_repository_provider.dart';
import '../services/firebase_messaging_service.dart';

class FirebaseDebugPage extends StatefulWidget {
  const FirebaseDebugPage({super.key});

  @override
  State<FirebaseDebugPage> createState() => _FirebaseDebugPageState();
}

class _FirebaseDebugPageState extends State<FirebaseDebugPage> {
  late final TextEditingController projectIdController;
  late final TextEditingController accessTokenController;
  late final TextEditingController targetController;
  late final TextEditingController titleController;
  late final TextEditingController bodyController;
  late final TextEditingController dataController;

  bool targetIsTopic = false;
  bool sending = false;
  bool refreshingToken = false;
  bool testingLaravel = false;
  String? sendResult;
  String? laravelResult;
  List<ApiConfig> apiConfigs = const <ApiConfig>[];
  ApiConfig? selectedApiConfig;

  @override
  void initState() {
    super.initState();
    _loadApiConfigs();
    final webProjectId = DefaultFirebaseOptions.web.projectId;
    projectIdController = TextEditingController(text: webProjectId);
    accessTokenController = TextEditingController();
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
      final response = await http.post(
        uri,
        headers: _laravelHeaders(config),
        body: jsonEncode(body),
      );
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
    projectIdController.dispose();
    accessTokenController.dispose();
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
        SnackBar(
          content: Text(token == null ? 'Could not get FCM token (check status above)' : 'FCM token updated'),
        ),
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

  Future<void> _sendViaFcmV1() async {
    final projectId = projectIdController.text.trim();
    final accessToken = accessTokenController.text.trim();
    final target = targetController.text.trim();

    if (projectId.isEmpty || accessToken.isEmpty || target.isEmpty) {
      setState(() {
        sendResult = 'Project ID, OAuth2 Bearer Token, and Target are required.';
      });
      return;
    }

    Map<String, String> dataMap;
    try {
      dataMap = _parseDataMap();
    } catch (e) {
      setState(() {
        sendResult = 'Invalid Data JSON: $e';
      });
      return;
    }

    setState(() {
      sending = true;
      sendResult = null;
    });

    final stopwatch = Stopwatch()..start();
    try {
      final uri = Uri.parse('https://fcm.googleapis.com/v1/projects/${Uri.encodeComponent(projectId)}/messages:send');
      final message = <String, dynamic>{
        if (targetIsTopic) 'topic': target else 'token': target,
        'notification': <String, String>{
          'title': titleController.text.trim(),
          'body': bodyController.text.trim(),
        },
        if (dataMap.isNotEmpty) 'data': dataMap,
      };

      final response = await http.post(
        uri,
        headers: <String, String>{
          'Authorization': 'Bearer $accessToken',
          'Content-Type': 'application/json; charset=UTF-8',
        },
        body: jsonEncode(<String, dynamic>{'message': message}),
      );
      stopwatch.stop();

      if (!mounted) return;
      setState(() {
        sendResult =
            'POST $uri\n'
            'Status: ${response.statusCode} (${stopwatch.elapsedMilliseconds} ms)\n\n'
            '${response.body.isEmpty ? '(empty body)' : response.body}';
      });
    } catch (e) {
      stopwatch.stop();
      if (!mounted) return;
      setState(() {
        sendResult = 'Send failed (${stopwatch.elapsedMilliseconds} ms): $e';
      });
    } finally {
      if (mounted) {
        setState(() => sending = false);
      }
    }
  }

  Future<void> _simulateReceive() async {
    Map<String, String> dataMap;
    try {
      dataMap = _parseDataMap();
    } catch (e) {
      setState(() {
        sendResult = 'Invalid Data JSON: $e';
      });
      return;
    }

    final simulated = RemoteMessage(
      messageId: 'local-sim-${DateTime.now().millisecondsSinceEpoch}',
      notification: RemoteNotification(
        title: titleController.text.trim(),
        body: bodyController.text.trim(),
      ),
      data: dataMap,
    );

    recordReceivedFcmMessage(simulated);
    await showLocalNotificationFromMessage(simulated);

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Simulated FCM message received & notification shown')),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Firebase Debug')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('FCM Status & Device Token', style: Theme.of(context).textTheme.titleMedium),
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
                        Text('Device Token:', style: Theme.of(context).textTheme.labelMedium),
                        const SizedBox(height: 4),
                        SelectableText(hasToken ? token : 'Not registered yet'),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            OutlinedButton.icon(
                              onPressed: refreshingToken ? null : _refreshToken,
                              icon: refreshingToken
                                  ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
                                  : const Icon(Icons.refresh),
                              label: Text(refreshingToken ? 'Registering…' : 'Refresh Token'),
                            ),
                            if (hasToken)
                              OutlinedButton.icon(
                                onPressed: () => _copyToken(token),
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
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Test Connection via Laravel API', style: Theme.of(context).textTheme.titleMedium),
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
                    onChanged: (value) => setState(() => selectedApiConfig = value),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: testingLaravel || selectedApiConfig == null ? null : _checkLaravelFirebaseStatus,
                        icon: const Icon(Icons.cloud_done_outlined),
                        label: const Text('GET Firebase Status'),
                      ),
                      FilledButton.icon(
                        onPressed: testingLaravel || selectedApiConfig == null ? null : _sendFcmViaLaravel,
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
                        color: Theme.of(context).colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: SelectableText(laravelResult!),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Send / Simulate FCM Message', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 12),
                TextField(
                  controller: projectIdController,
                  decoration: const InputDecoration(
                    labelText: 'Firebase Project ID',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment<bool>(value: false, label: Text('Device Token'), icon: Icon(Icons.smartphone)),
                    ButtonSegment<bool>(value: true, label: Text('Topic'), icon: Icon(Icons.tag)),
                  ],
                  selected: <bool>{targetIsTopic},
                  onSelectionChanged: (selection) {
                    setState(() {
                      targetIsTopic = selection.first;
                      targetController.text = targetIsTopic
                          ? defaultFcmTopic
                          : (fcmTokenNotifier.value ?? '');
                    });
                  },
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
                  controller: accessTokenController,
                  decoration: const InputDecoration(
                    labelText: 'OAuth2 Bearer Access Token (for real FCM v1 send)',
                    hintText: 'Paste token from gcloud auth print-access-token',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: titleController,
                  decoration: const InputDecoration(
                    labelText: 'Notification Title',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: bodyController,
                  decoration: const InputDecoration(
                    labelText: 'Notification Body',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: dataController,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'Data Payload (JSON)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: sending ? null : _sendViaFcmV1,
                      icon: sending
                          ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.send),
                      label: Text(sending ? 'Sending…' : 'Send via FCM v1'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _simulateReceive,
                      icon: const Icon(Icons.notifications_active_outlined),
                      label: const Text('Simulate Receive'),
                    ),
                  ],
                ),
                if (sendResult != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: SelectableText(sendResult!),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('Received FCM Messages', style: Theme.of(context).textTheme.titleMedium),
                    ),
                    TextButton.icon(
                      onPressed: () => receivedFcmMessagesNotifier.value = <RemoteMessage>[],
                      icon: const Icon(Icons.clear_all),
                      label: const Text('Clear'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ValueListenableBuilder<List<RemoteMessage>>(
                  valueListenable: receivedFcmMessagesNotifier,
                  builder: (_, messages, _) {
                    if (messages.isEmpty) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Text('No FCM messages received in this session yet.'),
                      );
                    }

                    return Column(
                      children: messages.map((msg) {
                        final title = msg.notification?.title ?? '(no notification title)';
                        final body = msg.notification?.body ?? '(no notification body)';
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.mark_email_read_outlined),
                          title: Text(title),
                          subtitle: SelectableText(
                            '$body\n'
                            'messageId: ${msg.messageId ?? 'n/a'}\n'
                            'data: ${jsonEncode(msg.data)}',
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
