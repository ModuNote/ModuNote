import 'package:flutter/material.dart';
import 'package:modu_note/workbench/collaboration/widgets/remote_collaboration_workspace_page.dart';
import 'package:modu_note/workbench/library/widgets/library_visual_tokens.dart';

/// Library-surface entry point for joining a remote collaboration session.
class LibraryJoinCollaborationButton extends StatelessWidget {
  /// Creates the library join-session action.
  const LibraryJoinCollaborationButton({super.key});

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      key: const Key('library-join-collaboration-button'),
      style: OutlinedButton.styleFrom(
        backgroundColor: LibraryVisualTokens.surfaceElevated,
      ),
      onPressed: () {
        showDialog<void>(
          context: context,
          builder: (BuildContext context) {
            return const _JoinCollaborationDialog();
          },
        );
      },
      icon: const Icon(Icons.group_add_outlined),
      label: const Text('Join session'),
    );
  }
}

/// Dialog that reserves the room-code join flow before signaling is wired.
class _JoinCollaborationDialog extends StatefulWidget {
  /// Creates the library join-session dialog.
  const _JoinCollaborationDialog();

  @override
  State<_JoinCollaborationDialog> createState() {
    return _JoinCollaborationDialogState();
  }
}

/// Mutable room-code entry state for the join-session dialog.
class _JoinCollaborationDialogState extends State<_JoinCollaborationDialog> {
  final TextEditingController _roomCodeController = TextEditingController();

  bool get _hasRoomCode {
    return _roomCodeController.text.trim().isNotEmpty;
  }

  @override
  void initState() {
    super.initState();
    _roomCodeController.addListener(_handleRoomCodeChanged);
  }

  @override
  void dispose() {
    _roomCodeController.removeListener(_handleRoomCodeChanged);
    _roomCodeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      key: const Key('library-join-collaboration-dialog'),
      title: const Text('Join collaboration'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'Join a host session without opening or modifying a local note.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: LibraryVisualTokens.mutedInk,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              key: const Key('library-collaboration-room-code-field'),
              controller: _roomCodeController,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                labelText: 'Room code',
                prefixIcon: Icon(Icons.tag_outlined),
              ),
              onSubmitted: (_) {
                if (_canJoin()) {
                  _openRemoteWorkspace();
                }
              },
            ),
            const SizedBox(height: 12),
            const _JoinStatusTile(),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          key: const Key('library-collaboration-cancel-button'),
          onPressed: () {
            Navigator.of(context).pop();
          },
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          key: const Key('library-collaboration-join-button'),
          onPressed: _canJoin() ? _openRemoteWorkspace : null,
          icon: const Icon(Icons.login),
          label: const Text('Join'),
        ),
      ],
    );
  }

  bool _canJoin() {
    return _hasRoomCode;
  }

  void _handleRoomCodeChanged() {
    setState(() {});
  }

  void _openRemoteWorkspace() {
    final String roomId = _roomCodeController.text.trim();
    final NavigatorState navigator = Navigator.of(context);
    navigator.pop();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      navigator.push(RemoteCollaborationWorkspacePage.route(roomId: roomId));
    });
  }
}

/// Compact status tile for the library join dialog.
class _JoinStatusTile extends StatelessWidget {
  /// Creates a join status tile.
  const _JoinStatusTile();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: LibraryVisualTokens.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: LibraryVisualTokens.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: <Widget>[
            const Icon(Icons.link_outlined, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Ready to join',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: LibraryVisualTokens.mutedInk,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
