import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/extensions/widgets/extension_widget_session.dart';

/// Verifies extension widget session dispatch and disposal.
void main() {
  test('tracks host command handler readiness in session summaries', () async {
    final ExtensionWidgetSessionRegistry registry =
        ExtensionWidgetSessionRegistry();
    addTearDown(registry.dispose);
    final ExtensionWidgetSession session = registry.createSession(
      extensionId: 'modunote.demo',
      panelId: 'modunote.demo.panel',
    );

    expect(registry.sessionSummaries.single.isCommandHandlerReady, isFalse);

    session.markCommandHandlerReady();
    expect(registry.sessionSummaries.single.isCommandHandlerReady, isTrue);

    session.markCommandHandlerUnavailable();
    expect(registry.sessionSummaries.single.isCommandHandlerReady, isFalse);

    await session.dispose();
    expect(session.summary.isCommandHandlerReady, isFalse);
  });

  test('dispatches widget-owned commands to active sessions', () async {
    final ExtensionWidgetSessionRegistry registry =
        ExtensionWidgetSessionRegistry();
    addTearDown(registry.dispose);
    final ExtensionWidgetSession session = registry.createSession(
      extensionId: 'modunote.demo',
      panelId: 'modunote.demo.panel',
    );
    final ExtensionWidgetCommandDispatcher dispatcher =
        ExtensionWidgetCommandDispatcher(sessionRegistry: registry);
    final Future<Object> nextMessage = session.messages.first;

    final bool dispatched = dispatcher.dispatch(
      extensionId: 'modunote.demo',
      commandId: 'demo.start',
    );
    final Object message = await nextMessage;

    expect(dispatched, isTrue);
    expect(message, isNotNull);
  });

  test(
    'returns structured results for active widget command delivery',
    () async {
      final ExtensionWidgetSessionRegistry registry =
          ExtensionWidgetSessionRegistry();
      addTearDown(registry.dispose);
      final ExtensionWidgetSession session = registry.createSession(
        extensionId: 'modunote.demo',
        panelId: 'modunote.demo.panel',
      );
      final ExtensionWidgetCommandDispatcher dispatcher =
          ExtensionWidgetCommandDispatcher(sessionRegistry: registry);
      final Future<Object> nextMessage = session.messages.first;

      final ExtensionWidgetCommandDispatchResult result = dispatcher
          .dispatchDetailed(
            extensionId: 'modunote.demo',
            commandId: 'demo.start',
            arguments: <String, Object?>{'source': 'test'},
          );
      final Object message = await nextMessage;

      expect(result.isAccepted, isTrue);
      expect(result.extensionId, 'modunote.demo');
      expect(result.commandId, 'demo.start');
      expect(message, isNotNull);
    },
  );

  test('fails widget-owned commands when no session is active', () {
    final ExtensionWidgetSessionRegistry registry =
        ExtensionWidgetSessionRegistry();
    addTearDown(registry.dispose);
    final ExtensionWidgetCommandDispatcher dispatcher =
        ExtensionWidgetCommandDispatcher(sessionRegistry: registry);

    expect(
      dispatcher.dispatch(
        extensionId: 'modunote.demo',
        commandId: 'demo.start',
      ),
      isFalse,
    );
  });

  test('returns stable reason when no widget session is active', () {
    final ExtensionWidgetSessionRegistry registry =
        ExtensionWidgetSessionRegistry();
    addTearDown(registry.dispose);
    final ExtensionWidgetCommandDispatcher dispatcher =
        ExtensionWidgetCommandDispatcher(sessionRegistry: registry);

    final ExtensionWidgetCommandDispatchResult result = dispatcher
        .dispatchDetailed(
          extensionId: 'modunote.demo',
          commandId: 'demo.start',
        );

    expect(result.isAccepted, isFalse);
    expect(result.reason, 'extension-widget-session-unavailable');
  });

  test('rejects widget-owned commands when the extension is disabled', () {
    final ExtensionWidgetSessionRegistry registry =
        ExtensionWidgetSessionRegistry();
    addTearDown(registry.dispose);
    registry.createSession(
      extensionId: 'modunote.demo',
      panelId: 'modunote.demo.panel',
    );
    final ExtensionWidgetCommandDispatcher dispatcher =
        ExtensionWidgetCommandDispatcher(
          sessionRegistry: registry,
          isExtensionEnabled: (String extensionId) {
            return false;
          },
        );

    expect(
      dispatcher.dispatch(
        extensionId: 'modunote.demo',
        commandId: 'demo.start',
      ),
      isFalse,
    );
  });

  test(
    'returns stable reason when the widget-owning extension is disabled',
    () {
      final ExtensionWidgetSessionRegistry registry =
          ExtensionWidgetSessionRegistry();
      addTearDown(registry.dispose);
      registry.createSession(
        extensionId: 'modunote.demo',
        panelId: 'modunote.demo.panel',
      );
      final ExtensionWidgetCommandDispatcher dispatcher =
          ExtensionWidgetCommandDispatcher(
            sessionRegistry: registry,
            isExtensionEnabled: (String extensionId) {
              return false;
            },
          );

      final ExtensionWidgetCommandDispatchResult result = dispatcher
          .dispatchDetailed(
            extensionId: 'modunote.demo',
            commandId: 'demo.start',
          );

      expect(result.isAccepted, isFalse);
      expect(result.reason, 'extension-disabled');
    },
  );

  test('does not let stale disposal remove a replacement session', () async {
    final ExtensionWidgetSessionRegistry registry =
        ExtensionWidgetSessionRegistry();
    addTearDown(registry.dispose);
    final ExtensionWidgetSession staleSession = registry.createSession(
      extensionId: 'modunote.demo',
      panelId: 'modunote.demo.panel',
    );
    final ExtensionWidgetSession replacementSession = registry.createSession(
      extensionId: 'modunote.demo',
      panelId: 'modunote.demo.panel',
    );

    await registry.disposeSessionIfActive(staleSession);

    expect(staleSession.isDisposed, isTrue);
    expect(replacementSession.isDisposed, isFalse);
    expect(registry.sessionForExtension('modunote.demo'), replacementSession);
  });
}
