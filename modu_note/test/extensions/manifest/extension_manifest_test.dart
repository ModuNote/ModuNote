import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/extensions/manifest/extension_manifest.dart';

/// Verifies npm package manifest parsing for ModuNote extensions.
void main() {
  test('parses a valid package manifest', () {
    final ExtensionPackageManifest package =
        ExtensionPackageManifest.fromJsonString(jsonEncode(_packageJson()));

    expect(package.packageName, 'modunote-lecture-timer');
    expect(package.moduNote.id, 'modunote.lecture-timer');
    expect(package.moduNote.contributes.panels.single.html, 'dist/index.html');
    expect(package.moduNote.capabilities.allowsWorkspaceSnapshotRead, isTrue);
  });

  test('rejects missing ModuNote metadata', () {
    expect(
      () => ExtensionPackageManifest.fromJsonString(
        jsonEncode(<String, Object?>{
          'name': 'missing-modunote',
          'version': '0.1.0',
        }),
      ),
      throwsA(
        isA<ExtensionManifestException>().having(
          (ExtensionManifestException error) => error.reason,
          'reason',
          'missing-map',
        ),
      ),
    );
  });

  test('rejects mixed-case identifiers and invalid capabilities', () {
    final Map<String, Object?> mixedCase = _packageJson(
      extensionId: 'modunote.lectureTimer',
    );
    final Map<String, Object?> mixedCasePanel = _packageJson(
      panelId: 'modunote.lectureTimer.panel',
    );
    final Map<String, Object?> mixedCaseCommand = _packageJson(
      commandId: 'lectureTimer.start',
    );
    final Map<String, Object?> invalidCapability = _packageJson(
      capabilities: <String>['commands:execute:lectureTimer.start'],
    );

    expect(
      () => ExtensionPackageManifest.fromJsonString(jsonEncode(mixedCase)),
      throwsA(isA<ExtensionManifestException>()),
    );
    expect(
      () => ExtensionPackageManifest.fromJsonString(jsonEncode(mixedCasePanel)),
      throwsA(isA<ExtensionManifestException>()),
    );
    expect(
      () =>
          ExtensionPackageManifest.fromJsonString(jsonEncode(mixedCaseCommand)),
      throwsA(isA<ExtensionManifestException>()),
    );
    expect(
      () => ExtensionPackageManifest.fromJsonString(
        jsonEncode(invalidCapability),
      ),
      throwsA(
        isA<ExtensionManifestException>().having(
          (ExtensionManifestException error) => error.reason,
          'reason',
          'invalid-capability-target',
        ),
      ),
    );
  });

  test(
    'rejects duplicate contribution ids and unsupported activation events',
    () {
      expect(
        () => ExtensionPackageManifest.fromJsonString(
          jsonEncode(_packageJson(duplicateCommandId: true)),
        ),
        throwsA(
          isA<ExtensionManifestException>().having(
            (ExtensionManifestException error) => error.reason,
            'reason',
            'duplicate-contribution-id',
          ),
        ),
      );
      expect(
        () => ExtensionPackageManifest.fromJsonString(
          jsonEncode(_packageJson(activationEvents: <String>['onCommand'])),
        ),
        throwsA(
          isA<ExtensionManifestException>().having(
            (ExtensionManifestException error) => error.reason,
            'reason',
            'unsupported-activation-event',
          ),
        ),
      );
    },
  );

  test('accepts host widget and reserved background command handlers', () {
    final ExtensionPackageManifest package =
        ExtensionPackageManifest.fromJsonString(
          jsonEncode(
            _packageJson(
              commandHandlers: <String, String>{
                'lecture-timer.start': 'widget',
                'lecture-timer.stop': 'host',
                'lecture-timer.archive': 'background',
              },
            ),
          ),
        );

    expect(
      package.moduNote.contributes.commands.map((
        ExtensionCommandContribution command,
      ) {
        return command.handler;
      }),
      <ExtensionCommandHandler>[
        ExtensionCommandHandler.widget,
        ExtensionCommandHandler.host,
        ExtensionCommandHandler.background,
      ],
    );
  });

  test('rejects unsupported command handlers', () {
    expect(
      () => ExtensionPackageManifest.fromJsonString(
        jsonEncode(
          _packageJson(
            commandHandlers: <String, String>{'lecture-timer.start': 'remote'},
          ),
        ),
      ),
      throwsA(
        isA<ExtensionManifestException>().having(
          (ExtensionManifestException error) => error.reason,
          'reason',
          'unsupported-command-handler',
        ),
      ),
    );
  });

  test('rejects unsafe and missing HTML asset paths', () {
    final Directory root = Directory.systemTemp.createTempSync(
      'modunote-extension-manifest-',
    );
    addTearDown(() {
      root.deleteSync(recursive: true);
    });
    File('${root.path}/package.json').writeAsStringSync('{}');

    expect(
      () => ExtensionPackageManifest.fromJsonString(
        jsonEncode(_packageJson(html: '../outside.html')),
        packageRootPath: root.path,
      ),
      throwsA(
        isA<ExtensionManifestException>().having(
          (ExtensionManifestException error) => error.reason,
          'reason',
          'unsafe-asset-path',
        ),
      ),
    );
    expect(
      () => ExtensionPackageManifest.fromJsonString(
        jsonEncode(_packageJson()),
        packageRootPath: root.path,
      ),
      throwsA(
        isA<ExtensionManifestException>().having(
          (ExtensionManifestException error) => error.reason,
          'reason',
          'missing-html-asset',
        ),
      ),
    );
  });
}

Map<String, Object?> _packageJson({
  String extensionId = 'modunote.lecture-timer',
  String panelId = 'modunote.lecture-timer.panel',
  String commandId = 'lecture-timer.start',
  String html = 'dist/index.html',
  List<String> activationEvents = const <String>['onWorkbenchReady'],
  List<String> capabilities = const <String>[
    'commands:execute:editor.history.undo',
    'events:read:stroke.committed',
    'state:read:workspace.snapshot',
  ],
  Map<String, String>? commandHandlers,
  bool duplicateCommandId = false,
}) {
  final Map<String, String> handlers =
      commandHandlers ?? <String, String>{commandId: 'widget'};
  return <String, Object?>{
    'name': 'modunote-lecture-timer',
    'version': '0.1.0',
    'moduNote': <String, Object?>{
      'id': extensionId,
      'displayName': 'Lecture Timer',
      'engines': <String, Object?>{'moduNote': '^0.1.0'},
      'activationEvents': activationEvents,
      'contributes': <String, Object?>{
        'panels': <Object?>[
          <String, Object?>{
            'id': panelId,
            'title': 'Lecture Timer',
            'placement': 'rightPanel',
            'html': html,
          },
        ],
        'commands': <Object?>[
          for (final MapEntry<String, String> handler in handlers.entries)
            <String, Object?>{
              'command': duplicateCommandId ? panelId : handler.key,
              'title': 'Start Timer',
              'handler': handler.value,
            },
        ],
      },
      'capabilities': capabilities,
    },
  };
}
