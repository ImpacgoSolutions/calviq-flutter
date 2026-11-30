// lib/widgets/note_dialog.dart
import 'package:flutter/material.dart';
import 'package:calviq/utils/app_theme.dart';

class NoteDialog extends StatefulWidget {
  final String title;
  final String action;
  final String cowTag;
  final Function(String) onConfirm;

  const NoteDialog({
    Key? key,
    required this.title,
    required this.action,
    required this.cowTag,
    required this.onConfirm,
  }) : super(key: key);

  @override
  State<NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<NoteDialog> {
  final TextEditingController _noteController = TextEditingController();
  bool _isSubmitting = false;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.edit_note,
            size: 48,
            color: Color(0xFF3B82F6),
          ),
          const SizedBox(height: 16),
          Text(
            'You are about to ${widget.action.toLowerCase()} ${widget.cowTag}',
            style: TextStyle(
              fontSize: 14,
              color: context.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _noteController,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: 'Add a note (optional)',
              hintText: 'Enter reason or additional information...',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _isSubmitting ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _isSubmitting
              ? null
              : () {
                  setState(() => _isSubmitting = true);
                  widget.onConfirm(_noteController.text);
                },
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF3B82F6),
          ),
          child: _isSubmitting
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : const Text('Confirm'),
        ),
      ],
    );
  }
}
