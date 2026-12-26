import 'package:anjus_duties/models/roster.dart';
import 'package:flutter/material.dart';

/// Asks what to call a roster that someone else shared. Returns null if
/// cancelled, and an empty text to go back to the original name.
Future<String?> askNickname(BuildContext context, Roster roster,
        {bool isDuplicate = false}) =>
    showDialog<String>(
      context: context,
      builder: (context) =>
          _NicknameDialog(roster: roster, isDuplicate: isDuplicate),
    );

class _NicknameDialog extends StatefulWidget {
  final Roster roster;

  /// Another saved roster already has this name.
  final bool isDuplicate;

  const _NicknameDialog({required this.roster, required this.isDuplicate});

  @override
  State<_NicknameDialog> createState() => _NicknameDialogState();
}

class _NicknameDialogState extends State<_NicknameDialog> {
  late final _controller = TextEditingController(text: widget.roster.nickname);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() => Navigator.pop(context, _controller.text);

  @override
  Widget build(BuildContext context) {
    final name = widget.roster.name;
    return AlertDialog(
      scrollable: true,
      title: Text(widget.isDuplicate ? 'Another $name' : 'Rename $name'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.isDuplicate
              ? 'You already have a roster called $name. Give this one a '
                  'nickname to tell them apart. Only you will see it.'
              : 'Only you will see this nickname. Leave it empty to use '
                  '$name again.'),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            autofocus: true,
            maxLength: 12,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              labelText: 'Nickname',
              fillColor: Theme.of(context).colorScheme.surface,
            ),
            onSubmitted: (_) => _save(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(widget.isDuplicate ? 'Not now' : 'Cancel'),
        ),
        TextButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}
