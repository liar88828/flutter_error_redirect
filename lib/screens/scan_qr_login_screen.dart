import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../core/api.dart';
import '../core/auth_session.dart';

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
      return null;
    }

    final savedPassword = await AuthSession.getPassword();
    if (savedPassword != null && savedPassword.isNotEmpty) {
      return savedPassword;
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
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan QR Login'),
        actions: [
          IconButton(
            tooltip: 'Enter token manually',
            onPressed: _promptManualToken,
            icon: const Icon(Icons.keyboard_outlined),
          ),
        ],
      ),
      body: _isCameraSupported && _controller != null
          ? _ScannerOverlayView(
              controller: _controller!,
              onDetect: _onDetect,
              onManualTap: _promptManualToken,
            )
          : _ManualQrFallbackView(
              controller: _manualTokenController,
              onSubmit: () => _processToken(_manualTokenController.text),
            ),
    );
  }
}

class _ScannerOverlayView extends StatelessWidget {
  const _ScannerOverlayView({
    required this.controller,
    required this.onDetect,
    required this.onManualTap,
  });

  final MobileScannerController controller;
  final void Function(BarcodeCapture) onDetect;
  final VoidCallback onManualTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: MobileScanner(controller: controller, onDetect: onDetect),
        ),
        RepaintBoundary(
          child: IgnorePointer(
            child: Center(
              child: Container(
                width: 250,
                height: 250,
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.all(Radius.circular(24)),
                  border: Border.all(color: colorScheme.primary, width: 3),
                  boxShadow: const [
                    BoxShadow(color: Color(0x40000000), blurRadius: 16, spreadRadius: 2),
                  ],
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 20,
          right: 20,
          bottom: 28,
          child: SafeArea(
            child: Center(
              child: RepaintBoundary(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: const BoxDecoration(
                    color: Color(0xB8000000),
                    borderRadius: BorderRadius.all(Radius.circular(20)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Align the QR code inside the frame',
                        style: theme.textTheme.bodyMedium?.copyWith(color: Colors.white),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Toggle flash',
                            onPressed: controller.toggleTorch,
                            icon: const Icon(Icons.flash_on_outlined, color: Colors.white),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            tooltip: 'Switch camera',
                            onPressed: controller.switchCamera,
                            icon: const Icon(Icons.cameraswitch_outlined, color: Colors.white),
                          ),
                          const SizedBox(width: 8),
                          TextButton.icon(
                            onPressed: onManualTap,
                            icon: const Icon(Icons.keyboard_outlined, color: Colors.white, size: 18),
                            label: const Text('Manual', style: TextStyle(color: Colors.white)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ManualQrFallbackView extends StatelessWidget {
  const _ManualQrFallbackView({
    required this.controller,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: const BorderRadius.all(Radius.circular(20)),
              side: BorderSide(color: colorScheme.outlineVariant),
            ),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: colorScheme.primaryContainer,
                        borderRadius: const BorderRadius.all(Radius.circular(18)),
                      ),
                      child: Icon(Icons.qr_code_2, size: 34, color: colorScheme.onPrimaryContainer),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Manual QR Approval',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Camera QR scanning is not supported on Windows desktop. Paste the QR token below to approve web login.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: controller,
                    decoration: const InputDecoration(
                      labelText: 'QR Token',
                      prefixIcon: Icon(Icons.key_outlined),
                      border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 48,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        shape: const RoundedRectangleBorder(
                          borderRadius: BorderRadius.all(Radius.circular(12)),
                        ),
                      ),
                      onPressed: onSubmit,
                      child: const Text('Submit Token'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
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
  late bool _obscure = widget.obscureText;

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
      obscureText: _obscure,
      autofocus: true,
      decoration: InputDecoration(
        hintText: widget.hintText,
        border: const OutlineInputBorder(),
        prefixIcon: widget.obscureText ? const Icon(Icons.password_outlined) : null,
        suffixIcon: widget.obscureText
            ? IconButton(
                onPressed: () => setState(() => _obscure = !_obscure),
                icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
              )
            : null,
      ),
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
