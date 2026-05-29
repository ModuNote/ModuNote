import 'dart:convert';
import 'dart:io';

import 'package:modu_note/contributions/workbench_contribution.dart';
import 'package:modu_note/extensions/host/extension_package_source_kind.dart';

/// Current ModuNote extension engine version supported by this host.
const String supportedModuNoteExtensionEngine = '0.1.0';

/// Stable identifier pattern shared by extension ids and command ids.
final RegExp extensionStableIdentifierPattern = RegExp(
  r'^[a-z][a-z0-9]*(?:[._-][a-z0-9]+)+$',
);

/// JSON map shape used by extension manifest parsing.
typedef ExtensionJsonMap = Map<String, Object?>;

/// Exception thrown when an extension package manifest is invalid.
class ExtensionManifestException implements Exception {
  /// Creates a manifest validation exception.
  const ExtensionManifestException({
    required this.reason,
    required this.field,
    this.message,
  });

  /// Stable reason used by diagnostics and tests.
  final String reason;

  /// Manifest field associated with the failure.
  final String field;

  /// Optional human-readable detail.
  final String? message;

  @override
  String toString() {
    final String detail = message == null ? '' : ': $message';
    return 'ExtensionManifestException($reason at $field$detail)';
  }
}

/// Handler owner for an extension-contributed command.
enum ExtensionCommandHandler {
  /// Command is routed through an existing public host command route.
  host,

  /// Command is dispatched to the owning active HTML widget session.
  widget,

  /// Reserved for a future background extension runtime.
  background,
}

/// Serialization helpers for [ExtensionCommandHandler].
extension ExtensionCommandHandlerSerialization on ExtensionCommandHandler {
  /// Stable manifest value.
  String get manifestValue {
    switch (this) {
      case ExtensionCommandHandler.host:
        return 'host';
      case ExtensionCommandHandler.widget:
        return 'widget';
      case ExtensionCommandHandler.background:
        return 'background';
    }
  }
}

/// Parsed npm package and ModuNote manifest metadata.
class ExtensionPackageManifest {
  /// Creates parsed package metadata.
  ExtensionPackageManifest({
    required this.packageName,
    required this.packageVersion,
    required this.moduNote,
    this.packageRootPath,
    this.sourceKind = ExtensionPackageSourceKind.unknown,
    this.installId,
    ExtensionWidgetAssetLocator? assetLocator,
  }) : assetLocator =
           assetLocator ??
           (packageRootPath == null
               ? null
               : ExtensionWidgetAssetLocator.fileSystem(
                   packageRootPath: packageRootPath,
                 ));

  /// npm package name.
  final String packageName;

  /// npm package version.
  final String packageVersion;

  /// ModuNote-specific manifest payload.
  final ModuNoteExtensionManifest moduNote;

  /// Absolute package root path when parsed from disk.
  final String? packageRootPath;

  /// Widget asset location for HTML panel rendering.
  final ExtensionWidgetAssetLocator? assetLocator;

  /// Package source kind used for diagnostics and manager display.
  final ExtensionPackageSourceKind sourceKind;

  /// Stable installed package id when this package came from app-owned storage.
  final String? installId;

  /// Returns a copy with host-owned source metadata attached.
  ExtensionPackageManifest withSource({
    required ExtensionPackageSourceKind sourceKind,
    String? installId,
  }) {
    return ExtensionPackageManifest(
      packageName: packageName,
      packageVersion: packageVersion,
      moduNote: moduNote,
      packageRootPath: packageRootPath,
      sourceKind: sourceKind,
      installId: installId ?? this.installId,
      assetLocator: assetLocator,
    );
  }

  /// Parses a package manifest from decoded JSON.
  factory ExtensionPackageManifest.fromJson(
    ExtensionJsonMap json, {
    String? packageRootPath,
    ExtensionWidgetAssetLocator? assetLocator,
    ExtensionPackageSourceKind sourceKind = ExtensionPackageSourceKind.unknown,
    String? installId,
  }) {
    final String packageName = _requiredString(json, 'name');
    final String packageVersion = _requiredString(json, 'version');
    final ModuNoteExtensionManifest moduNote =
        ModuNoteExtensionManifest.fromJson(
          _requiredMap(json, 'moduNote'),
          packageRootPath: packageRootPath,
        );
    return ExtensionPackageManifest(
      packageName: packageName,
      packageVersion: packageVersion,
      moduNote: moduNote,
      packageRootPath: packageRootPath,
      assetLocator: assetLocator,
      sourceKind: sourceKind,
      installId: installId,
    );
  }

  /// Parses a package manifest from a JSON string.
  factory ExtensionPackageManifest.fromJsonString(
    String contents, {
    String? packageRootPath,
    ExtensionWidgetAssetLocator? assetLocator,
    ExtensionPackageSourceKind sourceKind = ExtensionPackageSourceKind.unknown,
    String? installId,
  }) {
    final Object? decoded = jsonDecode(contents);
    if (decoded is! Map) {
      throw const ExtensionManifestException(
        reason: 'invalid-package-json',
        field: 'package.json',
      );
    }
    return ExtensionPackageManifest.fromJson(
      _asStringMap(decoded, 'package.json'),
      packageRootPath: packageRootPath,
      assetLocator: assetLocator,
      sourceKind: sourceKind,
      installId: installId,
    );
  }
}

/// Physical storage kind for extension widget assets.
enum ExtensionWidgetAssetLocationKind {
  /// Assets are read from a package directory on the local filesystem.
  fileSystem,

  /// Assets are read through Flutter's bundled application asset system.
  bundledAsset,
}

/// Locates package-relative HTML widget assets for one extension package.
class ExtensionWidgetAssetLocator {
  /// Creates a filesystem-backed widget asset locator.
  ExtensionWidgetAssetLocator.fileSystem({required this.packageRootPath})
    : kind = ExtensionWidgetAssetLocationKind.fileSystem,
      assetRootPath = null,
      assetPaths = const <String>{};

  /// Creates a bundled Flutter asset widget locator.
  ExtensionWidgetAssetLocator.bundled({
    required String assetRootPath,
    required Iterable<String> assetPaths,
  }) : kind = ExtensionWidgetAssetLocationKind.bundledAsset,
       packageRootPath = null,
       assetRootPath = _stripTrailingSlash(assetRootPath),
       assetPaths = Set<String>.unmodifiable(
         assetPaths.map(_normalizeAssetPath),
       );

  /// Storage kind used by this locator.
  final ExtensionWidgetAssetLocationKind kind;

  /// Package root when assets live on the local filesystem.
  final String? packageRootPath;

  /// Flutter asset root when assets are bundled with the app.
  final String? assetRootPath;

  /// Package-relative bundled asset paths available to the widget runtime.
  final Set<String> assetPaths;

  /// Returns whether the locator can provide [packageRelativePath].
  bool containsPackageAsset(String packageRelativePath) {
    switch (kind) {
      case ExtensionWidgetAssetLocationKind.fileSystem:
        return true;
      case ExtensionWidgetAssetLocationKind.bundledAsset:
        return assetPaths.contains(_normalizeAssetPath(packageRelativePath));
    }
  }

  /// Resolves a package-relative path to a Flutter asset key.
  String bundledAssetKey(String packageRelativePath) {
    final String? rootPath = assetRootPath;
    if (rootPath == null) {
      throw StateError('Filesystem assets do not have bundled asset keys.');
    }
    return '$rootPath/${_normalizeAssetPath(packageRelativePath)}';
  }
}

/// Parsed ModuNote-specific extension manifest metadata.
class ModuNoteExtensionManifest {
  /// Creates parsed ModuNote extension metadata.
  ModuNoteExtensionManifest({
    required this.id,
    required this.displayName,
    required this.engines,
    required this.activationEvents,
    required this.contributes,
    required this.capabilities,
  });

  /// Stable extension identifier.
  final String id;

  /// User-visible display name.
  final String displayName;

  /// Declared engine compatibility.
  final ExtensionEngineConstraint engines;

  /// Supported activation events.
  final List<String> activationEvents;

  /// Contributions declared by this extension.
  final ExtensionContributions contributes;

  /// Declared bridge capabilities.
  final ExtensionCapabilitySet capabilities;

  /// Parses ModuNote manifest metadata from JSON.
  factory ModuNoteExtensionManifest.fromJson(
    ExtensionJsonMap json, {
    String? packageRootPath,
  }) {
    final String id = _requiredStableId(json, 'id');
    final String displayName = _requiredString(json, 'displayName');
    final ExtensionEngineConstraint engines =
        ExtensionEngineConstraint.fromJson(_requiredMap(json, 'engines'));
    final List<String> activationEvents = _requiredStringList(
      json,
      'activationEvents',
    );
    _validateActivationEvents(activationEvents);
    final ExtensionContributions contributes = ExtensionContributions.fromJson(
      _requiredMap(json, 'contributes'),
      packageRootPath: packageRootPath,
    );
    final ExtensionCapabilitySet capabilities = ExtensionCapabilitySet.fromList(
      _requiredStringList(json, 'capabilities'),
    );
    return ModuNoteExtensionManifest(
      id: id,
      displayName: displayName,
      engines: engines,
      activationEvents: activationEvents,
      contributes: contributes,
      capabilities: capabilities,
    );
  }
}

/// ModuNote engine compatibility declaration.
class ExtensionEngineConstraint {
  /// Creates an engine constraint.
  const ExtensionEngineConstraint({required this.moduNote});

  /// Supported ModuNote version range.
  final String moduNote;

  /// Parses engine compatibility metadata.
  factory ExtensionEngineConstraint.fromJson(ExtensionJsonMap json) {
    final String moduNote = _requiredString(json, 'moduNote');
    if (moduNote != '^$supportedModuNoteExtensionEngine' &&
        moduNote != supportedModuNoteExtensionEngine) {
      throw ExtensionManifestException(
        reason: 'unsupported-engine',
        field: 'engines.moduNote',
        message: moduNote,
      );
    }
    return ExtensionEngineConstraint(moduNote: moduNote);
  }
}

/// Extension contribution declarations.
class ExtensionContributions {
  /// Creates contribution metadata.
  ExtensionContributions({
    required Iterable<ExtensionPanelContribution> panels,
    required Iterable<ExtensionCommandContribution> commands,
  }) : panels = List<ExtensionPanelContribution>.unmodifiable(panels),
       commands = List<ExtensionCommandContribution>.unmodifiable(commands);

  /// HTML panel contributions.
  final List<ExtensionPanelContribution> panels;

  /// Command contributions.
  final List<ExtensionCommandContribution> commands;

  /// Parses contribution metadata.
  factory ExtensionContributions.fromJson(
    ExtensionJsonMap json, {
    String? packageRootPath,
  }) {
    final List<ExtensionPanelContribution> panels =
        _optionalMapList(json, 'panels')
            .map((ExtensionJsonMap panelJson) {
              return ExtensionPanelContribution.fromJson(
                panelJson,
                packageRootPath: packageRootPath,
              );
            })
            .toList(growable: false);
    final List<ExtensionCommandContribution> commands = _optionalMapList(
      json,
      'commands',
    ).map(ExtensionCommandContribution.fromJson).toList(growable: false);
    _validateUniqueContributionIds(<String>[
      for (final ExtensionPanelContribution panel in panels) panel.id,
      for (final ExtensionCommandContribution command in commands) command.id,
    ]);
    return ExtensionContributions(panels: panels, commands: commands);
  }
}

/// HTML panel contribution declared by an extension.
class ExtensionPanelContribution {
  /// Creates a panel contribution declaration.
  const ExtensionPanelContribution({
    required this.id,
    required this.title,
    required this.placement,
    required this.html,
  });

  /// Stable panel contribution identifier.
  final String id;

  /// User-visible panel title.
  final String title;

  /// Workbench placement hint.
  final WorkbenchContributionPlacementHint placement;

  /// Validated package-relative HTML asset path.
  final String html;

  /// Parses a panel contribution from JSON.
  factory ExtensionPanelContribution.fromJson(
    ExtensionJsonMap json, {
    String? packageRootPath,
  }) {
    final String html = _requiredSafeRelativePath(json, 'html');
    if (packageRootPath != null) {
      final File htmlFile = File(_joinPackagePath(packageRootPath, html));
      if (!htmlFile.existsSync()) {
        throw ExtensionManifestException(
          reason: 'missing-html-asset',
          field: 'contributes.panels.html',
          message: html,
        );
      }
    }
    return ExtensionPanelContribution(
      id: _requiredStableId(json, 'id'),
      title: _requiredString(json, 'title'),
      placement: _placementFromManifest(_requiredString(json, 'placement')),
      html: html,
    );
  }
}

/// Command contribution declared by an extension.
class ExtensionCommandContribution {
  /// Creates a command contribution declaration.
  const ExtensionCommandContribution({
    required this.id,
    required this.title,
    required this.handler,
  });

  /// Stable command identifier.
  final String id;

  /// User-visible command title.
  final String title;

  /// Execution owner for this command.
  final ExtensionCommandHandler handler;

  /// Parses a command contribution from JSON.
  factory ExtensionCommandContribution.fromJson(ExtensionJsonMap json) {
    return ExtensionCommandContribution(
      id: _requiredStableId(json, 'command'),
      title: _requiredString(json, 'title'),
      handler: _handlerFromManifest(_requiredString(json, 'handler')),
    );
  }
}

/// Parsed extension bridge capabilities.
class ExtensionCapabilitySet {
  /// Creates a capability set.
  ExtensionCapabilitySet(Iterable<String> capabilities)
    : values = Set<String>.unmodifiable(capabilities) {
    for (final String capability in values) {
      _validateCapability(capability);
    }
  }

  /// Declared raw capability strings.
  final Set<String> values;

  /// Parses declared capabilities.
  factory ExtensionCapabilitySet.fromList(List<String> values) {
    return ExtensionCapabilitySet(values);
  }

  /// Whether a command can be executed through the bridge.
  bool allowsCommandExecution(String commandId) {
    return values.contains('commands:execute:$commandId');
  }

  /// Whether a public event can be read through the bridge.
  bool allowsEventRead(String eventName) {
    return values.contains('events:read:$eventName');
  }

  /// Whether workspace snapshot reads are allowed.
  bool get allowsWorkspaceSnapshotRead {
    return values.contains('state:read:workspace.snapshot');
  }

  /// Whether editor region screenshot capture is allowed.
  bool get allowsEditorRegionScreenshotCapture {
    return values.contains('capture:request:editor.region');
  }

  /// Whether image clipboard preparation is allowed.
  bool get allowsImageClipboardWrite {
    return values.contains('clipboard:write:image');
  }

  /// Whether opening an approved external target is allowed.
  bool allowsExternalOpen(String target) {
    return values.contains('external:open:$target');
  }
}

/// Returns whether [value] is a stable ModuNote extension identifier.
bool isStableExtensionIdentifier(String value) {
  return extensionStableIdentifierPattern.hasMatch(value);
}

void _validateActivationEvents(List<String> activationEvents) {
  for (final String event in activationEvents) {
    if (event != 'onWorkbenchReady') {
      throw ExtensionManifestException(
        reason: 'unsupported-activation-event',
        field: 'activationEvents',
        message: event,
      );
    }
  }
}

void _validateUniqueContributionIds(List<String> ids) {
  final Set<String> seen = <String>{};
  for (final String id in ids) {
    if (!seen.add(id)) {
      throw ExtensionManifestException(
        reason: 'duplicate-contribution-id',
        field: 'contributes',
        message: id,
      );
    }
  }
}

void _validateCapability(String capability) {
  const String commandPrefix = 'commands:execute:';
  const String eventPrefix = 'events:read:';
  if (capability.startsWith(commandPrefix)) {
    final String commandId = capability.substring(commandPrefix.length);
    if (!isStableExtensionIdentifier(commandId)) {
      throw ExtensionManifestException(
        reason: 'invalid-capability-target',
        field: 'capabilities',
        message: capability,
      );
    }
    return;
  }
  if (capability.startsWith(eventPrefix)) {
    final String eventName = capability.substring(eventPrefix.length);
    if (!isStableExtensionIdentifier(eventName)) {
      throw ExtensionManifestException(
        reason: 'invalid-capability-target',
        field: 'capabilities',
        message: capability,
      );
    }
    return;
  }
  if (capability == 'state:read:workspace.snapshot') {
    return;
  }
  if (capability == 'capture:request:editor.region' ||
      capability == 'clipboard:write:image') {
    return;
  }
  const String externalOpenPrefix = 'external:open:';
  if (capability.startsWith(externalOpenPrefix)) {
    final String target = capability.substring(externalOpenPrefix.length);
    if (!isStableExtensionIdentifier(target)) {
      throw ExtensionManifestException(
        reason: 'invalid-capability-target',
        field: 'capabilities',
        message: capability,
      );
    }
    return;
  }
  throw ExtensionManifestException(
    reason: 'invalid-capability',
    field: 'capabilities',
    message: capability,
  );
}

ExtensionCommandHandler _handlerFromManifest(String value) {
  switch (value) {
    case 'host':
      return ExtensionCommandHandler.host;
    case 'widget':
      return ExtensionCommandHandler.widget;
    case 'background':
      return ExtensionCommandHandler.background;
    default:
      throw ExtensionManifestException(
        reason: 'unsupported-command-handler',
        field: 'contributes.commands.handler',
        message: value,
      );
  }
}

WorkbenchContributionPlacementHint _placementFromManifest(String value) {
  switch (value) {
    case 'rightPanel':
      return WorkbenchContributionPlacementHint.rightPanel;
    case 'bottomPanel':
      return WorkbenchContributionPlacementHint.bottomPanel;
    case 'leftPanel':
      return WorkbenchContributionPlacementHint.leftPanel;
    default:
      throw ExtensionManifestException(
        reason: 'unsupported-placement',
        field: 'contributes.panels.placement',
        message: value,
      );
  }
}

String _requiredStableId(ExtensionJsonMap json, String key) {
  final String value = _requiredString(json, key);
  if (!isStableExtensionIdentifier(value)) {
    throw ExtensionManifestException(
      reason: 'invalid-stable-id',
      field: key,
      message: value,
    );
  }
  return value;
}

String _requiredSafeRelativePath(ExtensionJsonMap json, String key) {
  final String value = _requiredString(json, key);
  final Uri? uri = Uri.tryParse(value);
  final List<String> segments = value.replaceAll('\\', '/').split('/');
  final bool hasUnsafeSegment = segments.any((String segment) {
    return segment.isEmpty || segment == '.' || segment == '..';
  });
  if (uri == null ||
      uri.hasScheme ||
      value.startsWith('/') ||
      value.startsWith(r'\') ||
      hasUnsafeSegment) {
    throw ExtensionManifestException(
      reason: 'unsafe-asset-path',
      field: key,
      message: value,
    );
  }
  return value;
}

String _normalizeAssetPath(String path) {
  return path.replaceAll('\\', '/');
}

String _stripTrailingSlash(String path) {
  if (path.endsWith('/')) {
    return path.substring(0, path.length - 1);
  }
  return path;
}

String _joinPackagePath(String packageRootPath, String relativePath) {
  final String normalizedRoot = packageRootPath.endsWith(Platform.pathSeparator)
      ? packageRootPath.substring(0, packageRootPath.length - 1)
      : packageRootPath;
  return '$normalizedRoot${Platform.pathSeparator}${relativePath.replaceAll('/', Platform.pathSeparator)}';
}

String _requiredString(ExtensionJsonMap json, String key) {
  final Object? value = json[key];
  if (value is String && value.isNotEmpty) {
    return value;
  }
  throw ExtensionManifestException(reason: 'missing-string', field: key);
}

ExtensionJsonMap _requiredMap(ExtensionJsonMap json, String key) {
  final Object? value = json[key];
  if (value is Map) {
    return _asStringMap(value, key);
  }
  throw ExtensionManifestException(reason: 'missing-map', field: key);
}

List<String> _requiredStringList(ExtensionJsonMap json, String key) {
  final Object? value = json[key];
  if (value is! List) {
    throw ExtensionManifestException(reason: 'missing-list', field: key);
  }
  return value
      .map((Object? item) {
        if (item is String && item.isNotEmpty) {
          return item;
        }
        throw ExtensionManifestException(
          reason: 'invalid-list-item',
          field: key,
        );
      })
      .toList(growable: false);
}

List<ExtensionJsonMap> _optionalMapList(ExtensionJsonMap json, String key) {
  final Object? value = json[key];
  if (value == null) {
    return const <ExtensionJsonMap>[];
  }
  if (value is! List) {
    throw ExtensionManifestException(reason: 'invalid-list', field: key);
  }
  return value
      .map((Object? item) {
        if (item is Map) {
          return _asStringMap(item, key);
        }
        throw ExtensionManifestException(
          reason: 'invalid-list-item',
          field: key,
        );
      })
      .toList(growable: false);
}

ExtensionJsonMap _asStringMap(Map<dynamic, dynamic> map, String field) {
  final ExtensionJsonMap result = <String, Object?>{};
  for (final MapEntry<dynamic, dynamic> entry in map.entries) {
    if (entry.key is! String) {
      throw ExtensionManifestException(reason: 'non-string-key', field: field);
    }
    result[entry.key as String] = entry.value;
  }
  return result;
}
