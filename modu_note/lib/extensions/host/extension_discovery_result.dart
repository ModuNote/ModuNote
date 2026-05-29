import 'package:modu_note/extensions/host/extension_diagnostic.dart';
import 'package:modu_note/extensions/manifest/extension_manifest.dart';

/// Result of one extension discovery pass.
class ExtensionDiscoveryResult {
  /// Creates an extension discovery result.
  const ExtensionDiscoveryResult({
    required this.extensions,
    required this.diagnostics,
  });

  /// Valid discovered extension packages.
  final List<ExtensionPackageManifest> extensions;

  /// Diagnostics for rejected packages.
  final List<ExtensionDiagnostic> diagnostics;
}
