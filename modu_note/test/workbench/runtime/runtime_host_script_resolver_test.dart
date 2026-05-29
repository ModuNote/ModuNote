import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/workbench/runtime/runtime_host_script_resolver.dart';

/// Verifies runtime host script path resolution for checkouts and app bundles.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('returns checkout host script when it exists', () async {
    final Directory projectRoot = await Directory.systemTemp.createTemp(
      'runtime_checkout_',
    );
    addTearDown(() async {
      await projectRoot.delete(recursive: true);
    });
    final File hostScript = File('${projectRoot.path}/runtime_hosts/host.py');
    await hostScript.parent.create(recursive: true);
    await hostScript.writeAsString('print("checkout")');
    final RuntimeHostScriptResolver resolver = RuntimeHostScriptResolver(
      assetBundle: _FakeAssetBundle(<String, String>{
        'runtime_hosts/host.py': 'print("asset")',
      }),
    );

    final String resolvedPath = await resolver.resolveHostScript(
      projectRoot: projectRoot.path,
      relativePath: 'runtime_hosts/host.py',
      assetPath: 'runtime_hosts/host.py',
    );

    expect(resolvedPath, hostScript.path);
  });

  test(
    'materializes bundled host script when checkout path is missing',
    () async {
      final Directory projectRoot = await Directory.systemTemp.createTemp(
        'runtime_missing_checkout_',
      );
      final Directory cacheRoot = await Directory.systemTemp.createTemp(
        'runtime_asset_cache_',
      );
      addTearDown(() async {
        await projectRoot.delete(recursive: true);
        await cacheRoot.delete(recursive: true);
      });
      final RuntimeHostScriptResolver resolver = RuntimeHostScriptResolver(
        assetBundle: _FakeAssetBundle(<String, String>{
          'runtime_hosts/python/host.py': 'print("asset")',
        }),
        cacheDirectoryPath: cacheRoot.path,
      );

      final String resolvedPath = await resolver.resolvePythonHostScript(
        projectRoot: projectRoot.path,
      );

      final File resolvedFile = File(resolvedPath);
      expect(resolvedFile.existsSync(), isTrue);
      expect(resolvedFile.readAsStringSync(), 'print("asset")');
      expect(resolvedPath, contains(cacheRoot.path));
    },
  );

  test('materializes Flutter-bundled runtime host assets', () async {
    final Directory projectRoot = await Directory.systemTemp.createTemp(
      'runtime_asset_project_',
    );
    final Directory cacheRoot = await Directory.systemTemp.createTemp(
      'runtime_real_asset_cache_',
    );
    addTearDown(() async {
      await projectRoot.delete(recursive: true);
      await cacheRoot.delete(recursive: true);
    });
    final RuntimeHostScriptResolver resolver = RuntimeHostScriptResolver(
      cacheDirectoryPath: cacheRoot.path,
    );

    final String pythonHostPath = await resolver.resolvePythonHostScript(
      projectRoot: projectRoot.path,
    );
    final String javaScriptHostPath = await resolver
        .resolveJavaScriptHostScript(projectRoot: projectRoot.path);

    expect(File(pythonHostPath).readAsStringSync(), contains('json'));
    expect(File(javaScriptHostPath).readAsStringSync(), contains('JSON'));
  });
}

class _FakeAssetBundle extends CachingAssetBundle {
  _FakeAssetBundle(this.assets);

  final Map<String, String> assets;

  @override
  Future<ByteData> load(String key) async {
    final String? asset = assets[key];
    if (asset == null) {
      throw StateError('Missing test asset: $key');
    }
    final Uint8List bytes = utf8.encoder.convert(asset);
    return ByteData.view(bytes.buffer);
  }
}
