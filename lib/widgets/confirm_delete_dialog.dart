import 'package:material_ui/material_ui.dart';

Future<bool> confirmErrorDelete(
  BuildContext context, {
  required String targetLabel,
  required int count,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (_) => ConfirmDeleteDialog(targetLabel: targetLabel, count: count),
  );

  return confirmed == true;
}

class ConfirmDeleteDialog extends StatelessWidget {
  const ConfirmDeleteDialog({
    super.key,
    required this.targetLabel,
    required this.count,
  });

  final String targetLabel;
  final int count;

  @override
  Widget build(BuildContext context) {
    final noun = count == 1 ? 'error' : 'errors';
    return AlertDialog(
      title: const Text('Confirm delete'),
      content: Text(
        'Are you sure "$targetLabel" ($count $noun) is fixed or want to delete it?',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton.tonal(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Delete'),
        ),
      ],
    );
  }
}
