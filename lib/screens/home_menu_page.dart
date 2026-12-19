import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/auth_session.dart';
import '../models/fcm_message_record.dart';
import '../services/error_polling_service.dart';
import '../services/firebase_messaging_service.dart';
import '../widgets/auth_api_settings_dialog.dart';
import '../widgets/error_app_list_card.dart';
import 'app_error_classes_page.dart';
import 'firebase_debug_page.dart';
import 'scan_qr_login_screen.dart';

class HomeMenuPage extends StatefulWidget {
  const HomeMenuPage({super.key});

  @override
  State<HomeMenuPage> createState() => _HomeMenuPageState();
}

class _HomeMenuPageState extends State<HomeMenuPage> {
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    _ensureCompleteSession();
  }

  Future<void> _ensureCompleteSession() async {
    if (AuthSession.instance.currentUser != null && !await AuthSession.hasCompleteSession()) {
      await AuthSession.instance.clearLocalSession();
    }
  }

  Future<void> _openFirebaseDebug(BuildContext context) async {
    await Navigator.push<void>(context, MaterialPageRoute<void>(builder: (_) => const FirebaseDebugPage()));
  }

  Future<void> _openScanQrLogin(BuildContext context) async {
    final approved = await Navigator.push<bool>(context, MaterialPageRoute<bool>(builder: (_) => const ScanQrLogin()));
    if (approved == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Web login approved')));
    }
  }

  Future<void> _signOut(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => const _SignOutConfirmDialog(),
    );
    if (confirmed == true) {
      await AuthSession.instance.logout();
    }
  }

  Future<void> _openAppErrors(BuildContext context, String appName) async {
    await Navigator.push<void>(context, MaterialPageRoute<void>(builder: (_) => AppErrorClassesPage(appName: appName)));
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthSession.instance.currentUser;
    final userName = user?['name']?.toString().trim();
    final userEmail = user?['email']?.toString().trim() ?? 'Signed in';
    final displayName = (userName != null && userName.isNotEmpty) ? userName : userEmail;

    return Scaffold(
      appBar: AppBar(title: const Text('Error Redirect'), centerTitle: false),
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          _HomeTab(
            displayName: displayName,
            userEmail: userEmail,
            onScanQr: () => _openScanQrLogin(context),
            onTapApp: (appName) => _openAppErrors(context, appName),
          ),
          _QrTab(onScanQr: () => _openScanQrLogin(context)),
          _DebugTab(onOpenFirebaseDebug: () => _openFirebaseDebug(context), onTapTest: showTapTestNotif),
          _SettingsTab(
            displayName: displayName,
            userEmail: userEmail,
            onOpenApiSettings: () => showAuthApiSettingsDialog(context),
            onSignOut: () => _signOut(context),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) => setState(() => _selectedIndex = index),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(
            icon: Icon(Icons.qr_code_scanner_outlined),
            selectedIcon: Icon(Icons.qr_code_scanner),
            label: 'QR Login',
          ),
          NavigationDestination(
            icon: Icon(Icons.notifications_active_outlined),
            selectedIcon: Icon(Icons.notifications_active),
            label: 'Debug',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}

class _HomeTab extends StatelessWidget {
  const _HomeTab({required this.displayName, required this.userEmail, required this.onScanQr, required this.onTapApp});

  final String displayName;
  final String userEmail;
  final VoidCallback onScanQr;
  final ValueChanged<String> onTapApp;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return RefreshIndicator(
      onRefresh: loadSavedFcmMessages,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          RepaintBoundary(
            child: ValueListenableBuilder<String>(
              valueListenable: AuthApiConfig.baseUrlNotifier,
              builder: (context, serverUrl, _) => _AccountHeaderCard(
                displayName: displayName,
                subtitle: userEmail != displayName ? userEmail : serverUrl,
                serverUrl: serverUrl,
                onScanQr: onScanQr,
              ),
            ),
          ),
          const SizedBox(height: 16),
          ValueListenableBuilder<List<FcmMessageRecord>>(
            valueListenable: savedFcmMessagesNotifier,
            builder: (context, messages, _) {
              final appCount = messages.map((m) => m.appName).toSet().length;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _StatPill(icon: Icons.apps_outlined, label: 'Apps', value: '$appCount'),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _StatPill(
                          icon: Icons.mark_email_unread_outlined,
                          label: 'Messages',
                          value: '${messages.length}',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  RepaintBoundary(
                    child: Card(
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: colorScheme.outlineVariant),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: ErrorAppListCard(
                          // card master
                          messages: messages,
                          title: 'Received Messages',
                          onRefresh: loadSavedFcmMessages,
                          onClear: clearSavedFcmMessages,
                          onDeleteAppMessages: deleteSavedFcmMessages,
                          onTapApp: onTapApp,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _QrTab extends StatelessWidget {
  const _QrTab({required this.onScanQr});

  final VoidCallback onScanQr;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: colorScheme.outlineVariant),
            ),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleAvatar(
                    radius: 32,
                    backgroundColor: colorScheme.primaryContainer,
                    foregroundColor: colorScheme.onPrimaryContainer,
                    child: const Icon(Icons.qr_code_scanner, size: 32),
                  ),
                  const SizedBox(height: 16),
                  Text('QR Web Login', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Text(
                    'Scan the QR code displayed on the web login page or enter a token manually to approve sign-in.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: onScanQr,
                    icon: const Icon(Icons.qr_code_scanner),
                    label: const Text('Open QR Scanner'),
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

class _DebugTab extends StatelessWidget {
  const _DebugTab({required this.onOpenFirebaseDebug, required this.onTapTest});

  final VoidCallback onOpenFirebaseDebug;
  final VoidCallback onTapTest;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: colorScheme.outlineVariant),
          ),
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.notifications_active_outlined),
                title: const Text('Firebase Debug'),
                subtitle: const Text('Inspect FCM token, status, and live messages'),
                trailing: const Icon(Icons.chevron_right),
                onTap: onOpenFirebaseDebug,
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.touch_app_outlined),
                title: const Text('Test Notification'),
                subtitle: const Text('Trigger a local tap-test notification'),
                trailing: const Icon(Icons.play_arrow_outlined),
                onTap: onTapTest,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SettingsTab extends StatelessWidget {
  const _SettingsTab({
    required this.displayName,
    required this.userEmail,
    required this.onOpenApiSettings,
    required this.onSignOut,
  });

  final String displayName;
  final String userEmail;
  final VoidCallback onOpenApiSettings;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: colorScheme.outlineVariant),
          ),
          child: Column(
            children: [
              ListTile(leading: const Icon(Icons.person_outline), title: Text(displayName), subtitle: Text(userEmail)),
              const Divider(height: 1),
              ValueListenableBuilder<String>(
                valueListenable: AuthApiConfig.baseUrlNotifier,
                builder: (context, serverUrl, _) => ListTile(
                  leading: const Icon(Icons.settings_outlined),
                  title: const Text('API Settings'),
                  subtitle: Text(serverUrl),
                  trailing: const Icon(Icons.edit_outlined),
                  onTap: onOpenApiSettings,
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: Icon(Icons.logout, color: colorScheme.error),
                title: Text('Sign out', style: TextStyle(color: colorScheme.error)),
                subtitle: const Text('End your current session on this device'),
                onTap: onSignOut,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AccountHeaderCard extends StatelessWidget {
  const _AccountHeaderCard({
    required this.displayName,
    required this.subtitle,
    required this.serverUrl,
    required this.onScanQr,
  });

  final String displayName;
  final String subtitle;
  final String serverUrl;
  final VoidCallback onScanQr;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final initial = displayName.isNotEmpty ? displayName[0].toUpperCase() : 'U';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          colors: [colorScheme.primaryContainer.withValues(alpha: 0.85), colorScheme.surfaceContainerHighest],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: colorScheme.primary,
            foregroundColor: colorScheme.onPrimary,
            child: Text(initial, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: colorScheme.surface.withValues(alpha: 0.75),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    serverUrl,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filledTonal(tooltip: 'Quick QR Scan', onPressed: onScanQr, icon: const Icon(Icons.qr_code_2)),
        ],
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: colorScheme.primary),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: theme.textTheme.labelSmall?.copyWith(color: colorScheme.onSurfaceVariant)),
              Text(value, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            ],
          ),
        ],
      ),
    );
  }
}

class _SignOutConfirmDialog extends StatelessWidget {
  const _SignOutConfirmDialog();

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Sign out?'),
    content: const Text('Are you sure you want to sign out of this device?'),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
      FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Sign out')),
    ],
  );
}
