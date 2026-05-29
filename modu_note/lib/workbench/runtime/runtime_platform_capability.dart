import 'dart:io';

/// Describes process-backed script runtime support for the current platform.
class RuntimePlatformCapability {
  /// Creates a runtime platform capability descriptor.
  const RuntimePlatformCapability({required this.supportsProcessRuntime});

  /// Whether the platform can launch and supervise local subprocess hosts.
  final bool supportsProcessRuntime;
}

/// Resolves script runtime platform capabilities for the current app run.
RuntimePlatformCapability currentRuntimePlatformCapability() {
  return RuntimePlatformCapability(
    supportsProcessRuntime:
        Platform.isMacOS || Platform.isWindows || Platform.isLinux,
  );
}
