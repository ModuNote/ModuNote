import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:modu_note/extensions/host/extension_installed_store.dart';

/// Generates committed `.mnext` fixtures for archive verification tests.
Future<void> main(List<String> arguments) async {
  final Directory root = Directory('test/fixtures/extensions');
  if (root.existsSync()) {
    root.deleteSync(recursive: true);
  }
  Directory('${root.path}/valid').createSync(recursive: true);
  Directory('${root.path}/invalid').createSync(recursive: true);
  _writeArchive(
    File('${root.path}/valid/minimal.mnext'),
    _validArchiveEntries(
      extensionId: 'modunote.fixture-demo',
      version: '1.0.0',
    ),
  );
  _writeArchive(
    File('${root.path}/invalid/path-traversal.mnext'),
    <String, List<int>>{
      '../package.json': utf8.encode(
        jsonEncode(
          _packageJson(extensionId: 'modunote.bad-demo', version: '1.0.0'),
        ),
      ),
    },
  );
  _writeArchive(
    File('${root.path}/invalid/missing-package-json.mnext'),
    <String, List<int>>{'dist/widget/index.html': utf8.encode('<html></html>')},
  );
  _writeArchive(
    File('${root.path}/invalid/missing-widget-html.mnext'),
    <String, List<int>>{
      'package.json': utf8.encode(
        jsonEncode(
          _packageJson(extensionId: 'modunote.bad-demo', version: '1.0.0'),
        ),
      ),
    },
  );
  _writeArchive(
    File('${root.path}/invalid/invalid-semver.mnext'),
    _validArchiveEntries(
      extensionId: 'modunote.invalid-semver',
      version: '1.0',
    ),
  );
  _writeArchive(
    File('${root.path}/invalid/reserved-id.mnext'),
    _validArchiveEntries(
      extensionId: 'modunote.reserved-demo',
      version: '1.0.0',
    ),
  );
}

Map<String, List<int>> _validArchiveEntries({
  required String extensionId,
  required String version,
}) {
  return <String, List<int>>{
    'package.json': utf8.encode(
      jsonEncode(_packageJson(extensionId: extensionId, version: version)),
    ),
    'dist/widget/index.html': utf8.encode(
      '<!doctype html><html><body><script src="main.js"></script></body></html>',
    ),
    'dist/widget/main.js': utf8.encode('window.fixture = true;'),
  };
}

Map<String, Object?> _packageJson({
  required String extensionId,
  required String version,
}) {
  return <String, Object?>{
    'name': extensionId.replaceAll('.', '-'),
    'version': version,
    'moduNote': <String, Object?>{
      'id': extensionId,
      'displayName': 'Fixture Demo',
      'engines': <String, Object?>{'moduNote': '^0.1.0'},
      'activationEvents': <String>['onWorkbenchReady'],
      'contributes': <String, Object?>{
        'panels': <Object?>[
          <String, Object?>{
            'id': '$extensionId.panel',
            'title': 'Fixture Demo',
            'placement': 'rightPanel',
            'html': 'dist/widget/index.html',
          },
        ],
      },
      'capabilities': <String>['state:read:workspace.snapshot'],
    },
  };
}

void _writeArchive(File destination, Map<String, List<int>> entries) {
  destination.parent.createSync(recursive: true);
  final Archive archive = Archive();
  for (final String name in entries.keys.toList()..sort()) {
    final ArchiveFile file = ArchiveFile.bytes(name, entries[name]!);
    file.lastModTime = DateTime.utc(1980).millisecondsSinceEpoch ~/ 1000;
    archive.add(file);
  }
  destination.writeAsBytesSync(ZipEncoder().encodeBytes(archive));
  if (destination.path.endsWith('minimal.mnext')) {
    validateExtensionArchive(
      archiveBytes: destination.readAsBytesSync(),
      sourceFilename: destination.uri.pathSegments.last,
    );
  }
}
