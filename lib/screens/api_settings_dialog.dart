import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/api_config.dart';
import '../repositories/api_config_repository_provider.dart';

class ApiSettingsDialog extends StatefulWidget {
  const ApiSettingsDialog({super.key, this.config});

  final ApiConfig? config;

  @override
  State<ApiSettingsDialog> createState() => _ApiSettingsDialogState();
}

class _ApiSettingsDialogState extends State<ApiSettingsDialog> {
  final formKey = GlobalKey<FormState>();
  final nameController = TextEditingController();
  final urlController = TextEditingController();
  final tokenController = TextEditingController();
  bool loading = true;
  bool saving = false;
  bool obscureToken = true;

  @override
  void initState() {
    super.initState();
    _loadConfig();
  }

  Future<void> _loadConfig() async {
    try {
      final config = widget.config;
      if (config != null) {
        nameController.text = config.name;
        urlController.text = config.apiUrl;
        tokenController.text = config.apiToken;
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not load saved settings: $error')),
        );
      }
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _saveConfig() async {
    if (!formKey.currentState!.validate()) return;
    setState(() => saving = true);
    try {
      final name = nameController.text.trim();
      final apiUrl = urlController.text.trim().replaceFirst(RegExp(r'/+$'), '');
      final config = ApiConfig(
        id: widget.config?.id,
        name: name,
        apiUrl: apiUrl,
        apiToken: tokenController.text.trim(),
        isActive: widget.config?.isActive ?? false,
      );
      final savedId = widget.config == null
          ? await apiConfigRepository.create(config)
          : widget.config!.id;
      if (widget.config != null) {
        await apiConfigRepository.update(config);
      }
      final prefs = await SharedPreferences.getInstance();
      if (savedId != null) await prefs.remove('last_id_$savedId');
      await prefs.remove('last_id');
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save settings: $error')),
        );
      }
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  void dispose() {
    nameController.dispose();
    urlController.dispose();
    tokenController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.config == null
          ? 'Add API Configuration'
          : 'Edit API Configuration',
    ),
    content: SizedBox(
      width: 440,
      child: loading
          ? const SizedBox(
              height: 120,
              child: Center(child: CircularProgressIndicator()),
            )
          : Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: 'Configuration name',
                        hintText: 'Production, staging, local…',
                        border: OutlineInputBorder(),
                      ),
                      textCapitalization: TextCapitalization.words,
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Enter a configuration name'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: urlController,
                      decoration: const InputDecoration(
                        labelText: 'Web API URL (web_api)',
                        hintText: 'https://example.com/api',
                        border: OutlineInputBorder(),
                      ),
                      keyboardType: TextInputType.url,
                      validator: (value) {
                        final uri = Uri.tryParse(value?.trim() ?? '');
                        if (uri == null ||
                            !uri.hasAuthority ||
                            !['http', 'https'].contains(uri.scheme)) {
                          return 'Enter a valid http:// or https:// URL';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: tokenController,
                      obscureText: obscureToken,
                      decoration: InputDecoration(
                        labelText: 'API token (api_token)',
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          tooltip: obscureToken ? 'Show token' : 'Hide token',
                          icon: Icon(
                            obscureToken
                                ? Icons.visibility
                                : Icons.visibility_off,
                          ),
                          onPressed: () =>
                              setState(() => obscureToken = !obscureToken),
                        ),
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Enter the API token'
                          : null,
                    ),
                  ],
                ),
              ),
            ),
    ),
    actions: [
      TextButton(
        onPressed: saving ? null : () => Navigator.pop(context, false),
        child: const Text('Cancel'),
      ),
      FilledButton.icon(
        onPressed: loading || saving ? null : _saveConfig,
        icon: saving
            ? const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.save),
        label: Text(
          saving
              ? 'Saving…'
              : widget.config == null
              ? 'Add'
              : 'Save',
        ),
      ),
    ],
  );
}
