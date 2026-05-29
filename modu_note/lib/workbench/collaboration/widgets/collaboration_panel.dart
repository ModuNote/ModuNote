import 'dart:async';

import 'package:flutter/material.dart';
import 'package:modu_note/workbench/collaboration/collaboration_chat_store.dart';
import 'package:modu_note/workbench/collaboration/collaboration_models.dart';
import 'package:modu_note/workbench/collaboration/collaboration_session_coordinator.dart';

/// Warm cream and coral tokens used by collaboration document panels.
abstract final class _CollaborationPanelTokens {
  /// Elevated panel fill matching the document-first shell.
  static const Color panel = Color(0xFFF8F6F0);

  /// Raised control fill matching document chrome.
  static const Color control = Color(0xFFFFFDFA);

  /// Warm selected chip and grouped surface fill.
  static const Color selectedSurface = Color(0xFFEFE9DE);

  /// Primary warm ink text color.
  static const Color ink = Color(0xFF141413);

  /// Secondary warm text color.
  static const Color muted = Color(0xFF6C6A64);

  /// Warm hairline border color.
  static const Color hairline = Color(0xFFE6DFD8);

  /// Stronger panel outline used inside floating sheets.
  static const Color panelOutline = Color(0xFFD8D0C2);
}

enum _CollaborationPanelView { session, chat }

/// Warm document-shell panel for collaboration session controls and chat.
class CollaborationPanel extends StatefulWidget {
  /// Creates the collaboration panel surface.
  const CollaborationPanel({
    required this.coordinator,
    super.key,
    this.clientControls,
  });

  /// Route-scoped collaboration coordinator controlled by this panel.
  final CollaborationSessionCoordinator coordinator;

  /// Optional controls shown for joined client remote workspaces.
  final CollaborationClientSessionControls? clientControls;

  @override
  State<CollaborationPanel> createState() {
    return _CollaborationPanelState();
  }
}

/// Client-only remote session controls rendered inside the collaboration panel.
class CollaborationClientSessionControls {
  /// Creates controls for a joined client remote workspace session.
  const CollaborationClientSessionControls({
    required this.roomId,
    required this.canPersistRemoteCopy,
    required this.onSaveCopyPressed,
    required this.onImportPressed,
  });

  /// Collaboration room identifier entered by the joined client.
  final String roomId;

  /// Whether the latest remote document can currently be saved locally.
  final bool canPersistRemoteCopy;

  /// Saves a detached copy while staying in the remote collaboration session.
  final VoidCallback? onSaveCopyPressed;

  /// Imports a detached copy into the local library editor flow.
  final VoidCallback? onImportPressed;
}

class _CollaborationPanelState extends State<CollaborationPanel> {
  final TextEditingController _messageController = TextEditingController();
  _CollaborationPanelView _view = _CollaborationPanelView.session;

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return AnimatedBuilder(
      animation: widget.coordinator,
      builder: (BuildContext context, Widget? child) {
        final CollaborationSessionCoordinator coordinator = widget.coordinator;
        final CollaborationSessionState state = coordinator.state;
        if (_view == _CollaborationPanelView.chat &&
            coordinator.chatStore.unreadCount > 0) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _view == _CollaborationPanelView.chat) {
              coordinator.chatStore.markAllRead();
            }
          });
        }
        final Widget panelBody = _view == _CollaborationPanelView.session
            ? _CollaborationSessionView(
                coordinator: coordinator,
                state: state,
                canCreateRoom: _canCreateRoom(state),
                statusLabel: _statusLabel(state.status),
                clientControls: widget.clientControls,
              )
            : _CollaborationChatView(
                coordinator: coordinator,
                controller: _messageController,
              );
        final List<Widget> fixedChildren = <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.group_outlined,
                size: 18,
                color: _CollaborationPanelTokens.ink,
              ),
              const SizedBox(width: 8),
              Text(
                'Session',
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: _CollaborationPanelTokens.ink,
                ),
              ),
              const Spacer(),
              _CollaborationStatusPill(label: _statusLabel(state.status)),
            ],
          ),
          const SizedBox(height: 16),
          _CollaborationPanelSegments(
            selectedView: _view,
            unreadCount: coordinator.chatStore.unreadCount,
            onChanged: (_CollaborationPanelView view) {
              setState(() {
                _view = view;
              });
              if (view == _CollaborationPanelView.chat) {
                coordinator.chatStore.markAllRead();
              }
            },
          ),
          const SizedBox(height: 14),
        ];
        return DecoratedBox(
          decoration: BoxDecoration(
            color: _CollaborationPanelTokens.panel,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _CollaborationPanelTokens.panelOutline),
          ),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                if (!constraints.hasBoundedHeight) {
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[...fixedChildren, panelBody],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    ...fixedChildren,
                    Expanded(child: SingleChildScrollView(child: panelBody)),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  bool _canCreateRoom(CollaborationSessionState state) {
    return state.status == CollaborationSessionStatus.idle ||
        state.status == CollaborationSessionStatus.error ||
        state.status == CollaborationSessionStatus.closed;
  }

  String _statusLabel(CollaborationSessionStatus status) {
    return switch (status) {
      CollaborationSessionStatus.idle => 'Offline',
      CollaborationSessionStatus.creatingRoom => 'Creating',
      CollaborationSessionStatus.waitingForClient => 'Waiting',
      CollaborationSessionStatus.joiningRoom => 'Joining',
      CollaborationSessionStatus.signaling => 'Signaling',
      CollaborationSessionStatus.connectingPeer => 'Connecting',
      CollaborationSessionStatus.connected => 'Connected',
      CollaborationSessionStatus.error => 'Error',
      CollaborationSessionStatus.closed => 'Closed',
    };
  }
}

/// Segmented view selector for collaboration panel sections.
class _CollaborationPanelSegments extends StatelessWidget {
  /// Creates panel view segments.
  const _CollaborationPanelSegments({
    required this.selectedView,
    required this.unreadCount,
    required this.onChanged,
  });

  /// Currently selected panel view.
  final _CollaborationPanelView selectedView;

  /// Unread chat message count.
  final int unreadCount;

  /// Called when a segment is selected.
  final ValueChanged<_CollaborationPanelView> onChanged;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _CollaborationPanelTokens.control,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _CollaborationPanelTokens.hairline),
      ),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Row(
          children: <Widget>[
            Expanded(
              child: _CollaborationSegmentButton(
                key: const Key('collaboration-session-tab'),
                label: 'Session',
                selected: selectedView == _CollaborationPanelView.session,
                onPressed: () {
                  onChanged(_CollaborationPanelView.session);
                },
              ),
            ),
            Expanded(
              child: _CollaborationSegmentButton(
                key: const Key('collaboration-chat-tab'),
                label: unreadCount > 0 ? 'Chat $unreadCount' : 'Chat',
                selected: selectedView == _CollaborationPanelView.chat,
                onPressed: () {
                  onChanged(_CollaborationPanelView.chat);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One segment button in the collaboration panel switcher.
class _CollaborationSegmentButton extends StatelessWidget {
  /// Creates a segment button.
  const _CollaborationSegmentButton({
    required super.key,
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  /// Segment text.
  final String label;

  /// Whether this segment is selected.
  final bool selected;

  /// Selects the segment.
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: selected
            ? _CollaborationPanelTokens.ink
            : _CollaborationPanelTokens.muted,
        backgroundColor: selected
            ? _CollaborationPanelTokens.selectedSurface
            : Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
      ),
      child: Text(label, overflow: TextOverflow.ellipsis),
    );
  }
}

/// Session status and host controls section.
class _CollaborationSessionView extends StatelessWidget {
  /// Creates a session view.
  const _CollaborationSessionView({
    required this.coordinator,
    required this.state,
    required this.canCreateRoom,
    required this.statusLabel,
    required this.clientControls,
  });

  /// Active collaboration coordinator.
  final CollaborationSessionCoordinator coordinator;

  /// Current session state.
  final CollaborationSessionState state;

  /// Whether room creation is allowed.
  final bool canCreateRoom;

  /// Current session status label.
  final String statusLabel;

  /// Optional client controls for a joined remote workspace.
  final CollaborationClientSessionControls? clientControls;

  @override
  Widget build(BuildContext context) {
    final CollaborationClientSessionControls? controls = clientControls;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (controls == null)
          _CollaborationHostPane(
            state: state,
            onCreateRoom: canCreateRoom
                ? () {
                    coordinator.startHostSession();
                  }
                : null,
            onStop:
                state.status == CollaborationSessionStatus.closed ||
                    state.status == CollaborationSessionStatus.idle
                ? null
                : coordinator.stop,
          )
        else
          _CollaborationClientPane(
            state: state,
            statusLabel: statusLabel,
            controls: controls,
          ),
        if (state.error != null) ...<Widget>[
          const SizedBox(height: 12),
          _CollaborationErrorNotice(error: state.error!),
        ],
      ],
    );
  }
}

/// Client-side session metadata and persistence controls.
class _CollaborationClientPane extends StatelessWidget {
  /// Creates client session controls.
  const _CollaborationClientPane({
    required this.state,
    required this.statusLabel,
    required this.controls,
  });

  /// Current collaboration session state.
  final CollaborationSessionState state;

  /// Current session status label.
  final String statusLabel;

  /// Client persistence controls provided by the remote workspace route.
  final CollaborationClientSessionControls controls;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _CollaborationValueTile(label: 'Status', value: statusLabel),
        const SizedBox(height: 8),
        _CollaborationValueTile(label: 'Room code', value: controls.roomId),
        const SizedBox(height: 8),
        _CollaborationValueTile(label: 'Peer', value: _peerValue(state)),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.end,
          children: <Widget>[
            OutlinedButton.icon(
              key: const Key('remote-collaboration-save-copy-button'),
              onPressed: controls.canPersistRemoteCopy
                  ? controls.onSaveCopyPressed
                  : null,
              icon: const Icon(Icons.copy_all_outlined),
              label: const Text('Save copy'),
            ),
            FilledButton.icon(
              key: const Key('remote-collaboration-import-button'),
              onPressed: controls.canPersistRemoteCopy
                  ? controls.onImportPressed
                  : null,
              icon: const Icon(Icons.download_done_outlined),
              label: const Text('Import'),
            ),
          ],
        ),
      ],
    );
  }

  String _peerValue(CollaborationSessionState state) {
    if (state.remotePeerId != null) {
      return state.remotePeerId!;
    }
    if (state.status == CollaborationSessionStatus.connected) {
      return 'Connected';
    }
    return 'Not connected';
  }
}

/// Error notice rendered inside collaboration panels and dialogs.
class _CollaborationErrorNotice extends StatelessWidget {
  /// Creates an error notice.
  const _CollaborationErrorNotice({required this.error});

  /// Structured collaboration error to display.
  final CollaborationException error;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3EE),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE6B8A8)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Icon(Icons.error_outline, size: 18, color: Color(0xFF9B3F2E)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                error.message,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: const Color(0xFF7C3326)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Chat history and composer for the collaboration panel.
class _CollaborationChatView extends StatelessWidget {
  /// Creates a chat view.
  const _CollaborationChatView({
    required this.coordinator,
    required this.controller,
  });

  /// Active collaboration coordinator.
  final CollaborationSessionCoordinator coordinator;

  /// Text controller for the message composer.
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    final List<CollaborationChatEntry> messages =
        coordinator.chatStore.messages;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        DecoratedBox(
          decoration: BoxDecoration(
            color: _CollaborationPanelTokens.control,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _CollaborationPanelTokens.hairline),
          ),
          child: SizedBox(
            height: 240,
            child: messages.isEmpty
                ? const Center(
                    child: Text(
                      'No messages yet',
                      key: Key('collaboration-chat-empty-state'),
                    ),
                  )
                : ListView.separated(
                    key: const Key('collaboration-chat-message-list'),
                    padding: const EdgeInsets.all(12),
                    itemCount: messages.length,
                    separatorBuilder: (BuildContext context, int index) {
                      return const SizedBox(height: 8);
                    },
                    itemBuilder: (BuildContext context, int index) {
                      return _CollaborationChatBubble(
                        entry: messages[index],
                        onRetry:
                            messages[index].deliveryState ==
                                CollaborationChatDeliveryState.failed
                            ? () {
                                unawaited(
                                  coordinator.retryChatMessage(
                                    messages[index].messageId,
                                  ),
                                );
                              }
                            : null,
                      );
                    },
                  ),
          ),
        ),
        const SizedBox(height: 8),
        if (coordinator.chatStore.remoteTyping)
          Text(
            'Peer is typing',
            key: const Key('collaboration-chat-typing-indicator'),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: _CollaborationPanelTokens.muted,
              fontWeight: FontWeight.w700,
            ),
          ),
        if (!coordinator.state.chatReady)
          Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 6),
            child: Text(
              'Chat unavailable',
              key: const Key('collaboration-chat-unavailable-label'),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: _CollaborationPanelTokens.muted,
              ),
            ),
          )
        else
          const SizedBox(height: 6),
        _CollaborationChatComposer(
          controller: controller,
          enabled: coordinator.state.chatReady,
          onSubmit: (String body) {
            unawaited(coordinator.sendChatMessage(body));
          },
          onTyping: (bool isTyping) {
            unawaited(coordinator.sendChatTyping(isTyping: isTyping));
          },
        ),
      ],
    );
  }
}

/// One chat message bubble.
class _CollaborationChatBubble extends StatelessWidget {
  /// Creates a chat bubble.
  const _CollaborationChatBubble({required this.entry, required this.onRetry});

  /// Chat entry to display.
  final CollaborationChatEntry entry;

  /// Retries the message when it failed locally.
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final CrossAxisAlignment alignment = entry.isLocal
        ? CrossAxisAlignment.end
        : CrossAxisAlignment.start;
    final Color fill = entry.isLocal
        ? _CollaborationPanelTokens.selectedSurface
        : const Color(0xFFFFFFFF);
    return Column(
      crossAxisAlignment: alignment,
      children: <Widget>[
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _CollaborationPanelTokens.hairline),
            ),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    entry.body,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: _CollaborationPanelTokens.ink,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Text(
                        entry.senderRole.toJsonValue(),
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: _CollaborationPanelTokens.muted,
                        ),
                      ),
                      Text(
                        _formatChatTime(entry.sentAt),
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: _CollaborationPanelTokens.muted,
                        ),
                      ),
                      if (entry.isLocal)
                        Text(
                          _deliveryLabel(entry.deliveryState),
                          key: Key(
                            'collaboration-chat-delivery-${entry.messageId}',
                          ),
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: _CollaborationPanelTokens.muted,
                              ),
                        ),
                      if (onRetry != null)
                        TextButton.icon(
                          onPressed: onRetry,
                          icon: const Icon(Icons.refresh, size: 14),
                          label: const Text('Retry'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  String _deliveryLabel(CollaborationChatDeliveryState state) {
    return switch (state) {
      CollaborationChatDeliveryState.pending => 'Pending',
      CollaborationChatDeliveryState.sentLocally => 'Sent locally',
      CollaborationChatDeliveryState.failed => 'Failed',
      CollaborationChatDeliveryState.received => 'Received',
    };
  }

  String _formatChatTime(DateTime time) {
    final String hour = time.hour.toString().padLeft(2, '0');
    final String minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}

/// Bounded text composer for collaboration chat messages.
class _CollaborationChatComposer extends StatefulWidget {
  /// Creates a chat composer.
  const _CollaborationChatComposer({
    required this.controller,
    required this.enabled,
    required this.onSubmit,
    required this.onTyping,
  });

  /// Text controller owned by the panel.
  final TextEditingController controller;

  /// Whether message submission is currently available.
  final bool enabled;

  /// Sends a valid message body.
  final ValueChanged<String> onSubmit;

  /// Emits local typing state.
  final ValueChanged<bool> onTyping;

  @override
  State<_CollaborationChatComposer> createState() {
    return _CollaborationChatComposerState();
  }
}

class _CollaborationChatComposerState
    extends State<_CollaborationChatComposer> {
  static const Duration _typingIdleTimeout = Duration(seconds: 2);

  Timer? _typingIdleTimer;
  bool _hasText = false;
  bool _typingSent = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_handleTextChanged);
    _hasText = widget.controller.text.trim().isNotEmpty;
  }

  @override
  void didUpdateWidget(_CollaborationChatComposer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_handleTextChanged);
      widget.controller.addListener(_handleTextChanged);
      _hasText = widget.controller.text.trim().isNotEmpty;
    }
  }

  @override
  void dispose() {
    _typingIdleTimer?.cancel();
    widget.controller.removeListener(_handleTextChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: TextField(
            key: const Key('collaboration-chat-composer-field'),
            controller: widget.controller,
            enabled: widget.enabled,
            minLines: 1,
            maxLines: 3,
            decoration: InputDecoration(
              isDense: true,
              hintText: 'Message',
              filled: true,
              fillColor: _CollaborationPanelTokens.control,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(
                  color: _CollaborationPanelTokens.hairline,
                ),
              ),
            ),
            textInputAction: TextInputAction.send,
            onSubmitted: (_) {
              _submit();
            },
          ),
        ),
        const SizedBox(width: 8),
        IconButton.filled(
          key: const Key('collaboration-chat-send-button'),
          tooltip: 'Send message',
          onPressed: widget.enabled && _hasText ? _submit : null,
          icon: const Icon(Icons.send),
        ),
      ],
    );
  }

  void _handleTextChanged() {
    final bool hasText = widget.controller.text.trim().isNotEmpty;
    if (hasText != _hasText) {
      setState(() {
        _hasText = hasText;
      });
    }
    _typingIdleTimer?.cancel();
    if (!hasText) {
      _emitTyping(false);
      return;
    }
    _emitTyping(true);
    _typingIdleTimer = Timer(_typingIdleTimeout, () {
      _emitTyping(false);
    });
  }

  void _submit() {
    final String body = widget.controller.text.trim();
    if (!widget.enabled || body.isEmpty) {
      return;
    }
    widget.onSubmit(body);
    widget.controller.clear();
    _emitTyping(false);
  }

  void _emitTyping(bool isTyping) {
    if (_typingSent == isTyping) {
      return;
    }
    _typingSent = isTyping;
    widget.onTyping(isTyping);
  }
}

/// Status chip used by the collaboration panel.
class _CollaborationStatusPill extends StatelessWidget {
  /// Creates a status pill.
  const _CollaborationStatusPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _CollaborationPanelTokens.selectedSurface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: _CollaborationPanelTokens.hairline),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(
              Icons.circle,
              size: 8,
              color: _CollaborationPanelTokens.muted,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: _CollaborationPanelTokens.muted,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Host-only collaboration controls reserved for room creation.
class _CollaborationHostPane extends StatelessWidget {
  /// Creates host-mode controls.
  const _CollaborationHostPane({
    required this.state,
    required this.onCreateRoom,
    required this.onStop,
  });

  /// Current collaboration session state.
  final CollaborationSessionState state;

  /// Starts a host room when available.
  final VoidCallback? onCreateRoom;

  /// Stops the active host session.
  final VoidCallback? onStop;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          'Host this local note and share the room code with one client.',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: _CollaborationPanelTokens.muted,
          ),
        ),
        const SizedBox(height: 12),
        _CollaborationValueTile(
          label: 'Room code',
          value: state.roomId ?? 'Not started',
        ),
        const SizedBox(height: 8),
        _CollaborationValueTile(label: 'Peer', value: _peerValue(state)),
        const SizedBox(height: 12),
        FilledButton.icon(
          key: const Key('collaboration-create-room-button'),
          onPressed: onCreateRoom,
          icon: const Icon(Icons.add_link),
          label: const Text('Create room'),
        ),
        if (onStop != null) ...<Widget>[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const Key('collaboration-stop-room-button'),
            onPressed: onStop,
            icon: const Icon(Icons.link_off),
            label: const Text('Stop session'),
          ),
        ],
      ],
    );
  }

  String _peerValue(CollaborationSessionState state) {
    if (state.status == CollaborationSessionStatus.waitingForClient) {
      return 'Waiting for client';
    }
    if (state.remotePeerId != null) {
      return state.remotePeerId!;
    }
    return 'Not connected';
  }
}

/// Read-only value tile used by collaboration session panels.
class _CollaborationValueTile extends StatelessWidget {
  /// Creates a collaboration value tile.
  const _CollaborationValueTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _CollaborationPanelTokens.control,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _CollaborationPanelTokens.hairline),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: _CollaborationPanelTokens.muted,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: _CollaborationPanelTokens.ink,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
