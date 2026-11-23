import 'package:material_ui/material_ui.dart';

Future<bool> confirmErrorDelete(
  BuildContext context, {
  required String targetLabel,
  required int count,
}) async {
  final noun = count == 1 ? 'error' : 'errors';
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Confirm delete'),
      content: Text(
        'Are you sure "$targetLabel" ($count $noun) is fixed or want to delete it?',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Cancel'),
        ),
        FilledButton.tonal(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Delete'),
        ),
      ],
    ),
  );

  return confirmed == true;
}
