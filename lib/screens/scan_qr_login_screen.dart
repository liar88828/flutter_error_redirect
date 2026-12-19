import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../core/api.dart';

class ScanQrLogin extends StatefulWidget {
  const ScanQrLogin({super.key});

  @override
  State<ScanQrLogin> createState() => _ScanQrLoginState();
}

class _ScanQrLoginState extends State<ScanQrLogin> {
  MobileScannerController? _controller;
  final TextEditingController _manualTokenController = TextEditingController();
  bool _locked = false;

  bool get _isCameraSupported =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.macOS;

  @override
  void initState() {
    super.initState();
    if (_isCameraSupported) {
      _controller = MobileScannerController(
        formats: const [BarcodeFormat.qrCode],
        detectionSpeed: DetectionSpeed.noDuplicates,
      );
    }
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    final token = capture.barcodes.firstOrNull?.rawValue;
    if (token != null) {
      await _processToken(token);
    }
  }

  Future<void> _processToken(String rawToken) async {
    final token = rawToken.trim();
    if (_locked || token.isEmpty) {
      return;
    }
    _locked = true;

    try {
      final res = await dio.post<Map<String, dynamic>>('/qr-login/scan', data: {'token': token});
      final data = res.data ?? const <String, dynamic>{};
      final browser = data['browser']?.toString() ?? 'Unknown browser';
      final ip = data['ip']?.toString() ?? 'Unknown IP';

      if (!mounted) return;
      final ok = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Login to web?'),
          content: Text('$browser\nIP: $ip'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Approve')),
          ],
        ),
      );

      if (ok == true) {
        final password = await _verifyUser();
        if (password != null) {
          await dio.post<void>('/qr-login/approve', data: {'token': token, 'password': password});
          if (mounted) {
            Navigator.pop(context, true);
          }
          return;
        }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('QR expired or invalid')));
      }
    }

    _locked = false;
  }

  Future<String?> _verifyUser() async {
    final auth = LocalAuthentication();
    try {
      final supported = await auth.isDeviceSupported();
      if (supported) {
        final bio = await auth.authenticate(localizedReason: 'Confirm web login');
        if (!bio || !mounted) {
          return null;
        }
      }
    } catch (_) {
      // Fall back to password confirmation if biometrics are unavailable on this device.
    }

    if (!mounted) return null;
    final password = await showDialog<String>(
      context: context,
      builder: (_) => const _TextInputDialog(
        title: 'Confirm password',
        obscureText: true,
        confirmLabel: 'OK',
      ),
    );
    if (password == null || password.isEmpty) {
      return null;
    }

    return password;
  }

  Future<void> _promptManualToken() async {
    final token = await showDialog<String>(
      context: context,
      builder: (_) => const _TextInputDialog(
        title: 'Enter QR Token',
        hintText: 'Paste QR token',
        confirmLabel: 'Continue',
      ),
    );
    if (token != null && token.trim().isNotEmpty) {
      await _processToken(token);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    _manualTokenController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Scan QR Login'),
      actions: [
        IconButton(
          tooltip: 'Enter token manually',
          onPressed: _promptManualToken,
          icon: const Icon(Icons.keyboard),
        ),
      ],
    ),
    body: _isCameraSupported && _controller != null
        ? MobileScanner(controller: _controller!, onDetect: _onDetect)
        : Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Icon(Icons.qr_code_2, size: 64),
                    const SizedBox(height: 16),
                    const Text(
                      'Camera QR scanning is not supported on Windows desktop.\nPaste the QR token below to approve web login:',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _manualTokenController,
                      decoration: const InputDecoration(
                        labelText: 'QR Token',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () => _processToken(_manualTokenController.text),
                      child: const Text('Submit Token'),
                    ),
                  ],
                ),
              ),
            ),
          ),
  );
}

class _TextInputDialog extends StatefulWidget {
  const _TextInputDialog({
    required this.title,
    required this.confirmLabel,
    this.hintText,
    this.obscureText = false,
  });

  final String title;
  final String confirmLabel;
  final String? hintText;
  final bool obscureText;

  @override
  State<_TextInputDialog> createState() => _TextInputDialogState();
}

class _TextInputDialogState extends State<_TextInputDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      controller: _controller,
      obscureText: widget.obscureText,
      autofocus: true,
      decoration: widget.hintText != null ? InputDecoration(hintText: widget.hintText) : null,
      onSubmitted: (value) => Navigator.pop(context, value),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
      FilledButton(
        onPressed: () => Navigator.pop(context, _controller.text),
        child: Text(widget.confirmLabel),
      ),
    ],
  );
}
