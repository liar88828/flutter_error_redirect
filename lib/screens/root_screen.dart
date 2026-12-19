import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/auth_session.dart';
import 'home_menu_page.dart';
import 'login_screen.dart';

final authStateProvider = StreamProvider<Map<String, dynamic>?>((ref) async* {
  yield await AuthSession.instance.restore();
  yield* AuthSession.instance.stream;
});

class Root extends ConsumerWidget {
  const Root({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(authStateProvider)
        .when(
          loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
          error: (_, _) => const LoginScreen(),
          data: (user) => user == null ? const LoginScreen() : const HomeMenuPage(),
        );
  }
}
