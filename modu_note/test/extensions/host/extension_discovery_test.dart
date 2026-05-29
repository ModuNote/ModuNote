import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/extensions/host/extension_discovery.dart';

/// Verifies project-local extension discovery.
void main() {
  test('discovers valid packages under project-local extensions only', () {
    final Directory project = Directory.systemTemp.createTempSync(
      'modunote-extension-discovery-',
    );
    addTearDown(() {
      project.deleteSync(recursive: true);
    });
    _writePackage(project, 'valid');
    _writePackage(project.parent, 'outside');

    final ExtensionDiscoveryResult result = ProjectExtensionDiscoveryService(
      projectRootPath: project.path,
    ).discover();

    expect(result.extensions, hasLength(1));
    expect(result.extensions.single.moduNote.id, 'modunote.valid');
    expect(result.diagnostics, isEmpty);
  });

  test('keeps valid packages when one package is invalid', () {
    final Directory project = Directory.systemTemp.createTempSync(
      'modunote-extension-invalid-',
    );
    addTearDown(() {
      project.deleteSync(recursive: true);
    });
    _writePackage(project, 'valid');
    final Directory invalid = Directory('${project.path}/extensions/invalid')
      ..createSync(recursive: true);
    File('${invalid.path}/package.json').writeAsStringSync('not-json');

    final ExtensionDiscoveryResult result = ProjectExtensionDiscoveryService(
      projectRootPath: project.path,
    ).discover();

    expect(result.extensions, hasLength(1));
    expect(result.diagnostics.single.reason, 'invalid-package-json');
  });

  test('rejects path-escaped extension asset roots', () {
    final Directory project = Directory.systemTemp.createTempSync(
      'modunote-extension-escape-',
    );
    addTearDown(() {
      project.deleteSync(recursive: true);
    });
    _writePackage(project, 'escaped', html: '../outside.html');

    final ExtensionDiscoveryResult result = ProjectExtensionDiscoveryService(
      projectRootPath: project.path,
    ).discover();

    expect(result.extensions, isEmpty);
    expect(result.diagnostics.single.reason, 'unsafe-asset-path');
  });

  test('reports inaccessible extension roots as diagnostics', () {
    if (Platform.isWindows) {
      return;
    }
    final Directory project = Directory.systemTemp.createTempSync(
      'modunote-extension-inaccessible-',
    );
    final Directory extensionsRoot = Directory('${project.path}/extensions')
      ..createSync();
    addTearDown(() {
      Process.runSync('chmod', <String>['700', extensionsRoot.path]);
      project.deleteSync(recursive: true);
    });
    Process.runSync('chmod', <String>['000', extensionsRoot.path]);

    final ExtensionDiscoveryResult result = ProjectExtensionDiscoveryService(
      projectRootPath: project.path,
    ).discover();

    expect(result.extensions, isEmpty);
    expect(result.diagnostics.single.reason, 'inaccessible-extensions-root');
  });
}

void _writePackage(
  Directory project,
  String id, {
  String html = 'dist/index.html',
}) {
  final Directory package = Directory('${project.path}/extensions/$id')
    ..createSync(recursive: true);
  if (html == 'dist/index.html') {
    File('${package.path}/dist/index.html')
      ..createSync(recursive: true)
      ..writeAsStringSync('<html></html>');
  }
  File('${package.path}/package.json').writeAsStringSync(
    jsonEncode(<String, Object?>{
      'name': 'modunote-$id',
      'version': '0.1.0',
      'moduNote': <String, Object?>{
        'id': 'modunote.$id',
        'displayName': id,
        'engines': <String, Object?>{'moduNote': '^0.1.0'},
        'activationEvents': <String>['onWorkbenchReady'],
        'contributes': <String, Object?>{
          'panels': <Object?>[
            <String, Object?>{
              'id': 'modunote.$id.panel',
              'title': id,
              'placement': 'rightPanel',
              'html': html,
            },
          ],
        },
        'capabilities': <String>['state:read:workspace.snapshot'],
      },
    }),
  );
}
