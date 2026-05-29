import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/extensions/host/extension_installed_store.dart';
import 'package:modu_note/extensions/host/extension_semver.dart';

/// Verifies installed extension archive validation and storage behavior.
void main() {
  test('orders strict SemVer without using build metadata precedence', () {
    expect(
      ExtensionSemVer.parse(
        '1.2.0',
      ).compareTo(ExtensionSemVer.parse('1.2.0-beta.1')),
      isPositive,
    );
    expect(
      ExtensionSemVer.parse(
        '1.0.0+2',
      ).compareTo(ExtensionSemVer.parse('1.0.0+1')),
      0,
    );
    expect(() => ExtensionSemVer.parse('1.0'), throwsA(isA<Exception>()));
  });

  test('installs a valid archive and discovers the package', () async {
    final Directory root = await Directory.systemTemp.createTemp(
      'modunote-installed-store-',
    );
    final Directory packageRoot = await Directory.systemTemp.createTemp(
      'modunote-installed-package-',
    );
    addTearDown(() {
      if (root.existsSync()) {
        root.deleteSync(recursive: true);
      }
      if (packageRoot.existsSync()) {
        packageRoot.deleteSync(recursive: true);
      }
    });
    _writePackage(packageRoot, version: '1.0.0');
    final File archiveFile = File('${root.path}/demo.mnext')
      ..writeAsBytesSync(createExtensionArchiveBytes(packageRoot));
    final InstalledExtensionStore store = InstalledExtensionStore(
      rootDirectory: root,
    );

    final InstalledExtensionInstallPlan plan = await store
        .prepareInstallArchive(
          archiveFile: archiveFile,
          reservedExtensionIds: const <String>{},
          now: DateTime.utc(2026, 5, 27),
        );
    await store.commitInstallPlan(plan, allowReplacement: true);

    final result = store.discoverInstalledPackages(
      reservedExtensionIds: const <String>{},
    );
    expect(result.extensions.single.moduNote.id, 'modunote.installed-demo');
    expect(result.extensions.single.sourceKind.name, 'installed');
    expect(result.diagnostics, isEmpty);
  });

  test('recovers a corrupt installed index from backup', () async {
    final Directory root = await Directory.systemTemp.createTemp(
      'modunote-installed-store-recovery-',
    );
    final Directory packageRoot = await Directory.systemTemp.createTemp(
      'modunote-installed-package-recovery-',
    );
    addTearDown(() {
      if (root.existsSync()) {
        root.deleteSync(recursive: true);
      }
      if (packageRoot.existsSync()) {
        packageRoot.deleteSync(recursive: true);
      }
    });
    _writePackage(packageRoot, version: '1.0.0');
    final File archiveFile = File('${root.path}/demo.mnext')
      ..writeAsBytesSync(createExtensionArchiveBytes(packageRoot));
    final InstalledExtensionStore store = InstalledExtensionStore(
      rootDirectory: root,
    );
    final InstalledExtensionInstallPlan plan = await store
        .prepareInstallArchive(
          archiveFile: archiveFile,
          reservedExtensionIds: const <String>{},
        );
    await store.commitInstallPlan(plan, allowReplacement: true);
    store.indexFile.copySync(store.indexBackupFile.path);
    store.indexFile.writeAsStringSync('{bad json');

    final result = store.discoverInstalledPackages(
      reservedExtensionIds: const <String>{},
    );

    expect(result.extensions.single.moduNote.id, 'modunote.installed-demo');
    expect(
      result.diagnostics.single.reason,
      'installed-extension-index-recovered',
    );
    expect(
      store.indexFile.readAsStringSync(),
      store.indexBackupFile.readAsStringSync(),
    );
  });

  test('rejects reserved ids and downgrades without mutating state', () async {
    final Directory root = await Directory.systemTemp.createTemp(
      'modunote-installed-store-reject-',
    );
    final Directory packageRoot = await Directory.systemTemp.createTemp(
      'modunote-installed-package-reject-',
    );
    addTearDown(() {
      if (root.existsSync()) {
        root.deleteSync(recursive: true);
      }
      if (packageRoot.existsSync()) {
        packageRoot.deleteSync(recursive: true);
      }
    });
    final InstalledExtensionStore store = InstalledExtensionStore(
      rootDirectory: root,
    );
    _writePackage(packageRoot, version: '2.0.0');
    final File archiveFile = File('${root.path}/demo.mnext')
      ..writeAsBytesSync(createExtensionArchiveBytes(packageRoot));
    final InstalledExtensionInstallPlan plan = await store
        .prepareInstallArchive(
          archiveFile: archiveFile,
          reservedExtensionIds: const <String>{},
        );
    await store.commitInstallPlan(plan, allowReplacement: true);

    _writePackage(packageRoot, version: '1.0.0');
    archiveFile.writeAsBytesSync(createExtensionArchiveBytes(packageRoot));

    expect(
      () => store.prepareInstallArchive(
        archiveFile: archiveFile,
        reservedExtensionIds: const <String>{},
      ),
      throwsA(
        isA<InstalledExtensionStoreException>().having(
          (InstalledExtensionStoreException error) => error.reason,
          'reason',
          'extension-downgrade-rejected',
        ),
      ),
    );
    expect(
      store
          .discoverInstalledPackages(reservedExtensionIds: const <String>{})
          .extensions
          .single
          .packageVersion,
      '2.0.0',
    );

    expect(
      () => store.prepareInstallArchive(
        archiveFile: archiveFile,
        reservedExtensionIds: const <String>{'modunote.installed-demo'},
      ),
      throwsA(
        isA<InstalledExtensionStoreException>().having(
          (InstalledExtensionStoreException error) => error.reason,
          'reason',
          'reserved-extension-id',
        ),
      ),
    );
  });

  test('rejects unsafe archive entries', () {
    final List<int> traversalBytes = _archiveBytes(<String, List<int>>{
      '../package.json': utf8.encode(
        jsonEncode(_packageJson(version: '1.0.0')),
      ),
    });
    final List<int> parentSegmentBytes = _archiveBytes(<String, List<int>>{
      'dist/widget/../index.html': utf8.encode('<html></html>'),
    });

    expect(
      () => validateExtensionArchive(
        archiveBytes: traversalBytes,
        sourceFilename: 'bad.mnext',
      ),
      throwsA(
        isA<InstalledExtensionStoreException>().having(
          (InstalledExtensionStoreException error) => error.reason,
          'reason',
          'unsafe-archive-path',
        ),
      ),
    );
    expect(
      () => validateExtensionArchive(
        archiveBytes: parentSegmentBytes,
        sourceFilename: 'bad.mnext',
      ),
      throwsA(
        isA<InstalledExtensionStoreException>().having(
          (InstalledExtensionStoreException error) => error.reason,
          'reason',
          'unsafe-archive-path',
        ),
      ),
    );
  });

  test('reports capability changes for update confirmation', () async {
    final Directory root = await Directory.systemTemp.createTemp(
      'modunote-installed-store-capability-',
    );
    final Directory packageRoot = await Directory.systemTemp.createTemp(
      'modunote-installed-package-capability-',
    );
    addTearDown(() {
      if (root.existsSync()) {
        root.deleteSync(recursive: true);
      }
      if (packageRoot.existsSync()) {
        packageRoot.deleteSync(recursive: true);
      }
    });
    final InstalledExtensionStore store = InstalledExtensionStore(
      rootDirectory: root,
    );
    _writePackage(packageRoot, version: '1.0.0');
    final File archiveFile = File('${root.path}/demo.mnext')
      ..writeAsBytesSync(createExtensionArchiveBytes(packageRoot));
    final InstalledExtensionInstallPlan installPlan = await store
        .prepareInstallArchive(
          archiveFile: archiveFile,
          reservedExtensionIds: const <String>{},
        );
    await store.commitInstallPlan(installPlan, allowReplacement: true);

    _writePackage(
      packageRoot,
      version: '1.1.0',
      capabilities: const <String>[
        'state:read:workspace.snapshot',
        'clipboard:write:image',
      ],
    );
    archiveFile.writeAsBytesSync(createExtensionArchiveBytes(packageRoot));

    final InstalledExtensionInstallPlan updatePlan = await store
        .prepareInstallArchive(
          archiveFile: archiveFile,
          reservedExtensionIds: const <String>{},
        );

    expect(updatePlan.decision, InstalledExtensionInstallDecision.update);
    expect(updatePlan.existingPackage?.packageVersion, '1.0.0');
    expect(updatePlan.addedCapabilities, const <String>[
      'clipboard:write:image',
    ]);
  });
}

void _writePackage(
  Directory packageRoot, {
  required String version,
  List<String> capabilities = const <String>['state:read:workspace.snapshot'],
}) {
  if (packageRoot.existsSync()) {
    packageRoot.deleteSync(recursive: true);
  }
  Directory('${packageRoot.path}/dist/widget').createSync(recursive: true);
  File('${packageRoot.path}/package.json').writeAsStringSync(
    jsonEncode(_packageJson(version: version, capabilities: capabilities)),
  );
  File('${packageRoot.path}/dist/widget/index.html').writeAsStringSync(
    '<!doctype html><html><body><script src="main.js"></script></body></html>',
  );
  File(
    '${packageRoot.path}/dist/widget/main.js',
  ).writeAsStringSync('window.demo = true;');
}

Map<String, Object?> _packageJson({
  required String version,
  List<String> capabilities = const <String>['state:read:workspace.snapshot'],
}) {
  return <String, Object?>{
    'name': 'modunote-installed-demo',
    'version': version,
    'moduNote': <String, Object?>{
      'id': 'modunote.installed-demo',
      'displayName': 'Installed Demo',
      'engines': <String, Object?>{'moduNote': '^0.1.0'},
      'activationEvents': <String>['onWorkbenchReady'],
      'contributes': <String, Object?>{
        'panels': <Object?>[
          <String, Object?>{
            'id': 'modunote.installed-demo.panel',
            'title': 'Installed Demo',
            'placement': 'rightPanel',
            'html': 'dist/widget/index.html',
          },
        ],
      },
      'capabilities': capabilities,
    },
  };
}

List<int> _archiveBytes(Map<String, List<int>> entries) {
  final Archive archive = Archive();
  for (final MapEntry<String, List<int>> entry in entries.entries) {
    archive.add(ArchiveFile.bytes(entry.key, entry.value));
  }
  return ZipEncoder().encode(archive);
}
