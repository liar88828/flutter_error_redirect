import 'package:flutter/widget_previews.dart';
import 'package:material_ui/material_ui.dart';

import '../models/api_config.dart';
import '../models/fcm_message_record.dart';
import '../widgets/api_settings_dialog.dart';
import '../widgets/auth_api_settings_dialog.dart';
import '../widgets/confirm_delete_dialog.dart';
import '../widgets/error_app_list_card.dart';

@Preview(group: 'Widgets', name: 'ErrorAppListCard - With Messages', size: Size(420, 460))
Widget previewErrorAppListCard() {
  const sampleMessages = <FcmMessageRecord>[
    FcmMessageRecord(
      id: 1,
      messageId: 'prev-1',
      title: '[Billing] TimeoutException',
      body: 'Gateway timed out',
      data: {'id': '1', 'app': 'Billing', 'class': 'TimeoutException', 'message': 'Gateway timed out'},
      receivedAt: '2026-12-19T10:00:00+00:00',
    ),
    FcmMessageRecord(
      id: 2,
      messageId: 'prev-2',
      title: '[Billing] ValidationException',
      body: 'Invalid coupon code',
      data: {'id': '2', 'app': 'Billing', 'class': 'ValidationException', 'message': 'Invalid coupon code'},
      receivedAt: '2026-12-19T10:05:00+00:00',
    ),
    FcmMessageRecord(
      id: 3,
      messageId: 'prev-3',
      title: '[Auth] AuthException',
      body: 'Token expired',
      data: {'id': '3', 'app': 'Auth', 'class': 'AuthException', 'message': 'Token expired'},
      receivedAt: '2026-12-19T10:10:00+00:00',
    ),
  ];

  return Scaffold(
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: ErrorAppListCard(
        messages: sampleMessages,
        title: 'Received Messages',
        onRefresh: () {},
        onClear: () {},
        onDeleteAppMessages: (_) {},
        onTapApp: (_) {},
      ),
    ),
  );
}

@Preview(group: 'Widgets', name: 'ErrorAppListCard - Empty', size: Size(420, 220))
Widget previewErrorAppListCardEmpty() {
  return Scaffold(
    body: Padding(
      padding: const EdgeInsets.all(16),
      child: ErrorAppListCard(
        messages: const [],
        title: 'Received Messages',
        onRefresh: () {},
        onTapApp: (_) {},
      ),
    ),
  );
}

@Preview(group: 'Widgets', name: 'ApiSettingsDialog - Add', size: Size(480, 440))
Widget previewApiSettingsDialogAdd() => const Scaffold(
  body: Center(child: ApiSettingsDialog()),
);

@Preview(group: 'Widgets', name: 'ApiSettingsDialog - Edit', size: Size(480, 440))
Widget previewApiSettingsDialogEdit() => const Scaffold(
  body: Center(
    child: ApiSettingsDialog(
      config: ApiConfig(
        id: 1,
        name: 'Production',
        apiUrl: 'https://short-url.test/api',
        apiToken: 'sample-token',
      ),
    ),
  ),
);

@Preview(group: 'Widgets', name: 'AuthApiSettingsDialog', size: Size(420, 360))
Widget previewAuthApiSettingsDialog() => const Scaffold(
  body: Center(child: AuthApiSettingsDialog()),
);

@Preview(group: 'Widgets', name: 'ConfirmDeleteDialog', size: Size(420, 280))
Widget previewConfirmDeleteDialog() => const Scaffold(
  body: Center(child: ConfirmDeleteDialog(targetLabel: 'Billing', count: 3)),
);
