import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/extensions/bridge/extension_bridge.dart';
import 'package:modu_note/extensions/bridge/extension_bridge_models.dart';
import 'package:modu_note/extensions/manifest/extension_manifest.dart';

/// Verifies the command timeline recorder package manifest and bridge contract.
void main() {
  test('discovers the command timeline recorder panel and capabilities', () {
    final ExtensionPackageManifest recorder = _readBundledManifest(
      'command-timeline-recorder',
    );

    expect(recorder.packageName, 'modunote-command-timeline-recorder');
    expect(recorder.moduNote.displayName, 'Command Macro Pad');
    expect(recorder.moduNote.contributes.panels, hasLength(1));
    expect(
      recorder.moduNote.contributes.panels.single.id,
      'modunote.command-timeline-recorder.panel',
    );
    expect(
      recorder.moduNote.contributes.panels.single.title,
      'Command Macro Pad',
    );
    expect(
      recorder.moduNote.contributes.panels.single.html,
      'dist/widget/index.html',
    );
    expect(recorder.moduNote.contributes.commands, hasLength(1));
    expect(
      recorder.moduNote.contributes.commands.single.id,
      'command-timeline-recorder.record',
    );
    expect(
      recorder.moduNote.contributes.commands.single.handler,
      ExtensionCommandHandler.widget,
    );
    expect(recorder.moduNote.capabilities.values, <String>{
      'commands:execute:editor.history.undo',
      'commands:execute:editor.history.redo',
    });
    expect(
      recorder.moduNote.capabilities.values,
      isNot(contains('state:read:workspace.snapshot')),
    );
    expect(
      recorder.moduNote.capabilities.values,
      isNot(contains('events:read:stroke.committed')),
    );
  });

  test(
    'routes declared undo and redo commands while rejecting unauthorized commands',
    () async {
      final ExtensionPackageManifest recorder = _readRecorderManifest();
      final List<String> executedCommands = <String>[];
      final ExtensionBridge bridge = ExtensionBridge(
        extensionId: recorder.moduNote.id,
        capabilities: recorder.moduNote.capabilities,
        commandExecutor:
            (String commandId, Map<String, Object?> arguments) async {
              executedCommands.add(commandId);
              return <String, Object?>{'commandId': commandId};
            },
      );
      addTearDown(bridge.dispose);

      final ExtensionBridgeResponse undoResponse = await _executeCommand(
        bridge,
        recorder.moduNote.id,
        'request-1',
        'editor.history.undo',
      );
      final ExtensionBridgeResponse redoResponse = await _executeCommand(
        bridge,
        recorder.moduNote.id,
        'request-2',
        'editor.history.redo',
      );
      final ExtensionBridgeResponse blockedResponse = await _executeCommand(
        bridge,
        recorder.moduNote.id,
        'request-3',
        'editor.selection.delete',
      );

      expect(undoResponse.isSuccess, isTrue);
      expect(redoResponse.isSuccess, isTrue);
      expect(blockedResponse.error?.code, 'permission-denied');
      expect(executedCommands, <String>[
        'editor.history.undo',
        'editor.history.redo',
      ]);
    },
  );
}

/// Reads the bundled command timeline recorder manifest from disk.
ExtensionPackageManifest _readRecorderManifest() {
  return _readBundledManifest('command-timeline-recorder');
}

/// Reads a bundled extension manifest from generated Flutter assets.
ExtensionPackageManifest _readBundledManifest(String packageDirName) {
  final File packageJson = File(
    '${Directory.current.path}${Platform.pathSeparator}'
    'assets${Platform.pathSeparator}extensions${Platform.pathSeparator}'
    '$packageDirName${Platform.pathSeparator}package.json',
  );
  return ExtensionPackageManifest.fromJsonString(
    packageJson.readAsStringSync(),
  );
}

/// Sends one command execution bridge request.
Future<ExtensionBridgeResponse> _executeCommand(
  ExtensionBridge bridge,
  String extensionId,
  String requestId,
  String commandId,
) {
  return bridge.handle(
    ExtensionBridgeRequest(
      requestId: requestId,
      extensionId: extensionId,
      type: 'command.execute',
      payload: <String, Object?>{'commandId': commandId},
    ),
  );
}
