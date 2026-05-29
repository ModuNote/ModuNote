import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/extensions/manifest/extension_manifest.dart';

/// Verifies the Gemini screenshot assistant package manifest.
void main() {
  test(
    'discovers the Gemini screenshot assistant panel and narrow capabilities',
    () {
      final ExtensionPackageManifest extension = _readBundledManifest(
        'a-gemini-screenshot-assistant',
      );

      expect(extension.packageName, 'modunote-gemini-screenshot-assistant');
      expect(
        extension.moduNote.contributes.panels.single.id,
        'modunote.gemini-screenshot-assistant.panel',
      );
      expect(
        extension.moduNote.contributes.panels.single.html,
        'dist/widget/index.html',
      );
      expect(extension.moduNote.capabilities.values, <String>{
        'capture:request:editor.region',
        'clipboard:write:image',
        'external:open:gemini.web',
      });
      expect(
        extension.moduNote.capabilities.allowsCommandExecution(
          'editor.history.undo',
        ),
        isFalse,
      );
      expect(
        extension.moduNote.capabilities.allowsWorkspaceSnapshotRead,
        isFalse,
      );
    },
  );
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
