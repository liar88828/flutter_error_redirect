import 'dart:async';
import 'dart:convert';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/auth_session.dart';
import 'error_polling_service.dart';
import 'firebase_messaging_service.dart';

class LoginChallengeService {
  LoginChallengeService._();

  static final LoginChallengeService instance = LoginChallengeService._();

  Timer? _pollTimer;
  bool _running = false;
  bool _dialogOpen = false;
  final Set<String> _handledTokens = <String>{};
  Map<String, dynamic>? _latestChallenge;

  void start() {
    if (_running) {
      return;
    }
    _running = true;
    _syncFcmToken();
    _pollOnce();
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) => _pollOnce());
  }

  void stop() {
    _running = false;
    _pollTimer?.cancel();
    _pollTimer = null;
    _latestChallenge = null;
  }

  Future<void> _syncFcmToken() async {
    final fcmToken = fcmTokenNotifier.value;
    if (fcmToken == null || fcmToken.isEmpty) {
      return;
    }
    try {
      await dio.post<void>('/device/fcm-token', data: {'fcm_token': fcmToken});
    } catch (_) {
      // Best-effort registration.
    }
  }

  Future<void> _pollOnce() async {
    if (!_running || AuthSession.instance.currentUser == null) {
      return;
    }

    try {
      final response = await dio.get<Map<String, dynamic>>('/login-challenge/pending');
      final challenge = response.data?['challenge'];
      if (challenge is! Map<String, dynamic>) {
        return;
      }

      final token = challenge['token']?.toString() ?? '';
      if (token.isEmpty || _handledTokens.contains(token)) {
        return;
      }

      _handledTokens.add(token);
      _latestChallenge = challenge;

      await _showChallengeNotification(challenge);
      await openChallengeDialog(challenge);
    } catch (_) {
      // Ignore transient polling errors.
    }
  }

  Future<void> _showChallengeNotification(Map<String, dynamic> challenge) async {
    try {
      await initNotif();
      final browser = challenge['browser']?.toString() ?? 'Web Browser';
      final ip = challenge['ip']?.toString() ?? '-';
      await notif.show(
        id: 900001,
        title: 'Sign-in approval required',
        body: '$browser ($ip) — Tap to select your verification number',
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'errors',
            'Errors',
            channelDescription: 'Notifications for error log alerts',
            importance: Importance.max,
            priority: Priority.max,
          ),
          iOS: DarwinNotificationDetails(),
          macOS: DarwinNotificationDetails(),
          windows: WindowsNotificationDetails(),
        ),
        payload: jsonEncode({'type': 'login_challenge', ...challenge}),
      );
    } catch (_) {
      // Ignore notification errors on unsupported platforms.
    }
  }

  Future<void> openChallengeFromPayload(Map<String, dynamic> payload) async {
    final challenge = payload.containsKey('options') ? payload : _latestChallenge;
    if (challenge != null) {
      await openChallengeDialog(challenge);
    }
  }

  Future<void> openChallengeDialog(Map<String, dynamic> challenge) async {
    final context = navigatorKey.currentContext;
    if (context == null || !context.mounted || _dialogOpen) {
      return;
    }

    final token = challenge['token']?.toString() ?? '';
    final rawOptions = challenge['options'];
    final options = rawOptions is List ? rawOptions.map((e) => int.tryParse(e.toString())).whereType<int>().toList() : <int>[];
    if (token.isEmpty || options.isEmpty) {
      return;
    }

    _dialogOpen = true;
    try {
      final result = await showDialog<Map<String, dynamic>>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _LoginChallengeDialog(
          token: token,
          options: options,
          browser: challenge['browser']?.toString() ?? 'Web Browser',
          ip: challenge['ip']?.toString() ?? '-',
        ),
      );

      final currentContext = navigatorKey.currentContext;
      if (result != null && currentContext != null && currentContext.mounted) {
        final approved = result['approved'] == true;
        final message = approved ? 'Web login approved' : 'Sign-in denied';
        ScaffoldMessenger.of(currentContext).showSnackBar(SnackBar(content: Text(message)));
      }
    } finally {
      _dialogOpen = false;
    }
  }
}

class _LoginChallengeDialog extends StatefulWidget {
  const _LoginChallengeDialog({
    required this.token,
    required this.options,
    required this.browser,
    required this.ip,
  });

  final String token;
  final List<int> options;
  final String browser;
  final String ip;

  @override
  State<_LoginChallengeDialog> createState() => _LoginChallengeDialogState();
}

class _LoginChallengeDialogState extends State<_LoginChallengeDialog> {
  bool _submitting = false;

  Future<void> _respond({int? number, bool deny = false}) async {
    if (_submitting) return;
    setState(() => _submitting = true);

    try {
      final response = await dio.post<Map<String, dynamic>>(
        '/login-challenge/respond',
        data: {
          'token': widget.token,
          if (number != null) 'number': number,
          if (deny) 'deny': true,
        },
      );
      if (mounted) {
        Navigator.pop(context, response.data ?? <String, dynamic>{'approved': false});
      }
    } catch (_) {
      if (mounted) {
        Navigator.pop(context, <String, dynamic>{'approved': false});
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Approve sign-in?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('${widget.browser}\nIP: ${widget.ip}'),
          const SizedBox(height: 12),
          const Text('Tap the number shown on your browser:'),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: widget.options
                .map(
                  (numOption) => SizedBox(
                    width: 78,
                    height: 48,
                    child: FilledButton.tonal(
                      onPressed: _submitting ? null : () => _respond(number: numOption),
                      child: Text(
                        '$numOption',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => _respond(deny: true),
          child: const Text('Deny'),
        ),
      ],
    );
  }
}
