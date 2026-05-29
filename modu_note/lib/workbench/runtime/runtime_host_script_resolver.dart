import 'dart:io';

import 'package:flutter/services.dart';

/// Resolves bundled runtime host scripts to executable filesystem paths.
class RuntimeHostScriptResolver {
  /// Creates a resolver backed by a Flutter asset bundle.
  RuntimeHostScriptResolver({
    AssetBundle? assetBundle,
    String? cacheDirectoryPath,
  }) : _assetBundle = assetBundle ?? rootBundle,
       _cacheDirectoryPath = cacheDirectoryPath;

  final AssetBundle _assetBundle;
  final String? _cacheDirectoryPath;

  /// Resolves the Python JSON-RPC host script.
  Future<String> resolvePythonHostScript({required String projectRoot}) {
    return resolveHostScript(
      projectRoot: projectRoot,
      relativePath: 'runtime_hosts/python/host.py',
      assetPath: 'runtime_hosts/python/host.py',
    );
  }

  /// Resolves the JavaScript JSON-RPC host script.
  Future<String> resolveJavaScriptHostScript({required String projectRoot}) {
    return resolveHostScript(
      projectRoot: projectRoot,
      relativePath: 'runtime_hosts/javascript/host.mjs',
      assetPath: 'runtime_hosts/javascript/host.mjs',
    );
  }

  /// Resolves a host script from the checkout or materializes its asset copy.
  Future<String> resolveHostScript({
    required String projectRoot,
    required String relativePath,
    required String assetPath,
  }) async {
    final File checkoutFile = File('$projectRoot/$relativePath');
    if (checkoutFile.existsSync()) {
      return checkoutFile.path;
    }

    final String scriptSource = await _assetBundle.loadString(assetPath);
    final File materializedFile = File(
      '${await _hostCacheDirectoryPath()}/$relativePath',
    );
    await materializedFile.parent.create(recursive: true);
    await materializedFile.writeAsString(scriptSource);
    return materializedFile.path;
  }

  Future<String> _hostCacheDirectoryPath() async {
    final String? cacheDirectoryPath = _cacheDirectoryPath;
    if (cacheDirectoryPath != null) {
      return cacheDirectoryPath;
    }
    return '${Directory.systemTemp.path}/modu_note_runtime_hosts';
  }
}
