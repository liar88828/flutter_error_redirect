import 'package:material_ui/material_ui.dart';

import '../core/api.dart';

Future<void> showAuthApiSettingsDialog(BuildContext context) async {
  final updated = await showDialog<bool>(
    context: context,
    builder: (_) => const AuthApiSettingsDialog(),
  );
  if (updated == true && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('API URL set to ${AuthApiConfig.currentBaseUrl}')),
    );
  }
}

class AuthApiSettingsDialog extends StatefulWidget {
  const AuthApiSettingsDialog({super.key});

  @override
  State<AuthApiSettingsDialog> createState() => _AuthApiSettingsDialogState();
}

class _AuthApiSettingsDialogState extends State<AuthApiSettingsDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _baseUrlController;
  late final TextEditingController _hostController;

  @override
  void initState() {
    super.initState();
    _baseUrlController = TextEditingController(text: AuthApiConfig.currentBaseUrl);
    _hostController = TextEditingController(text: AuthApiConfig.currentHost ?? '');
  }

  @override
  void dispose() {
    _baseUrlController.dispose();
    _hostController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    await AuthApiConfig.save(
      baseUrl: _baseUrlController.text,
      host: _hostController.text,
    );
    if (mounted) {
      Navigator.pop(context, true);
    }
  }

  Future<void> _reset() async {
    await AuthApiConfig.reset();
    if (mounted) {
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('API Settings'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _baseUrlController,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'API Base URL',
                hintText: 'http://172.16.14.245:8000/api',
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                final trimmed = value?.trim() ?? '';
                final uri = Uri.tryParse(trimmed);
                if (uri == null ||
                    !uri.hasScheme ||
                    !(uri.isScheme('http') || uri.isScheme('https')) ||
                    uri.host.isEmpty) {
                  return 'Enter a valid http:// or https:// URL';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _hostController,
              decoration: const InputDecoration(
                labelText: 'Host Header (optional)',
                hintText: 'short-url.test',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: _reset, child: const Text('Reset')),
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}
