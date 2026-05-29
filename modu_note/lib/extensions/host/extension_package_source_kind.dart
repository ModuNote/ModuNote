/// Source kind for one discovered extension package.
enum ExtensionPackageSourceKind {
  /// Source was not attached to the package.
  unknown,

  /// First-party extension assets bundled with the app.
  bundled,

  /// Development packages discovered from the project `extensions/` directory.
  projectLocal,

  /// User-installed packages stored in app-owned extension storage.
  installed,
}

/// Display helpers for [ExtensionPackageSourceKind].
extension ExtensionPackageSourceKindLabel on ExtensionPackageSourceKind {
  /// User-visible short source label.
  String get label {
    switch (this) {
      case ExtensionPackageSourceKind.unknown:
        return 'Unknown';
      case ExtensionPackageSourceKind.bundled:
        return 'Bundled';
      case ExtensionPackageSourceKind.projectLocal:
        return 'Project local';
      case ExtensionPackageSourceKind.installed:
        return 'Installed';
    }
  }
}
