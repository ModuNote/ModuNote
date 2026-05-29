import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:modu_note/extensions/host/extension_diagnostic.dart';
import 'package:modu_note/extensions/host/extension_discovery_result.dart';
import 'package:modu_note/extensions/host/extension_package_source_kind.dart';
import 'package:modu_note/extensions/host/extension_semver.dart';
import 'package:modu_note/extensions/manifest/extension_manifest.dart';
import 'package:path/path.dart' as path;

/// Current installed extension index schema version.
const int installedExtensionIndexSchemaVersion = 1;

/// Default archive extension for user-installable extension packages.
const String moduNoteExtensionArchiveExtension = '.mnext';

/// Validates and persists user-installed extension packages.
class InstalledExtensionStore {
  /// Creates an installed extension store under [rootDirectory].
  const InstalledExtensionStore({required this.rootDirectory});

  /// App-owned installed extension root directory.
  final Directory rootDirectory;

  /// Installed extension index file.
  File get indexFile {
    return File('${rootDirectory.path}${Platform.pathSeparator}index.json');
  }

  /// Recoverable backup for the installed extension index.
  File get indexBackupFile {
    return File('${indexFile.path}.bak');
  }

  /// Installed package directory root.
  Directory get packagesDirectory {
    return Directory('${rootDirectory.path}${Platform.pathSeparator}packages');
  }

  /// Previews an archive before the user confirms installation.
  Future<InstalledExtensionInstallPlan> prepareInstallArchive({
    required File archiveFile,
    required Set<String> reservedExtensionIds,
    DateTime? now,
  }) async {
    final Uint8List archiveBytes = archiveFile.readAsBytesSync();
    final ValidatedExtensionArchive archive = validateExtensionArchive(
      archiveBytes: archiveBytes,
      sourceFilename: path.basename(archiveFile.path),
    );
    if (reservedExtensionIds.contains(archive.package.moduNote.id)) {
      throw InstalledExtensionStoreException(
        reason: 'reserved-extension-id',
        message: 'Installed extension uses a reserved extension id.',
        extensionId: archive.package.moduNote.id,
      );
    }
    final InstalledExtensionIndex index = loadIndex();
    final InstalledExtensionRecord? existing = index.selectedRecordForExtension(
      archive.package.moduNote.id,
    );
    final ExtensionPackageManifest? existingPackage = existing == null
        ? null
        : _packageForRecord(existing);
    final InstalledExtensionInstallDecision decision = _installDecision(
      archive: archive,
      existing: existing,
    );
    return InstalledExtensionInstallPlan(
      package: archive.package,
      entries: archive.entries,
      sourceFilename: archive.sourceFilename,
      contentDigest: archive.contentDigest,
      installId: _newInstallId(now ?? DateTime.now().toUtc()),
      installedAt: now ?? DateTime.now().toUtc(),
      decision: decision,
      existingRecord: existing,
      existingPackage: existingPackage,
    );
  }

  /// Installs a previously prepared archive plan.
  Future<InstalledExtensionRecord> commitInstallPlan(
    InstalledExtensionInstallPlan plan, {
    required bool allowReplacement,
  }) async {
    if (plan.decision.requiresConfirmation && !allowReplacement) {
      throw InstalledExtensionStoreException(
        reason: 'install-confirmation-required',
        message: 'Installing this extension requires user confirmation.',
        extensionId: plan.package.moduNote.id,
      );
    }
    rootDirectory.createSync(recursive: true);
    packagesDirectory.createSync(recursive: true);
    final Directory stagingDirectory = Directory(
      '${rootDirectory.path}${Platform.pathSeparator}.staging'
      '${Platform.pathSeparator}${plan.installId}',
    );
    final Directory packageDirectory = Directory(
      '${packagesDirectory.path}${Platform.pathSeparator}${plan.installId}',
    );
    try {
      if (stagingDirectory.existsSync()) {
        stagingDirectory.deleteSync(recursive: true);
      }
      stagingDirectory.createSync(recursive: true);
      _writeArchiveEntries(plan.entries, stagingDirectory);
      final InstalledExtensionRecord record = InstalledExtensionRecord(
        extensionId: plan.package.moduNote.id,
        packageName: plan.package.packageName,
        packageVersion: plan.package.packageVersion,
        installId: plan.installId,
        contentDigest: plan.contentDigest,
        sourceFilename: plan.sourceFilename,
        installedAt: plan.installedAt,
        packageRootPath: packageDirectory.path,
      );
      final InstalledExtensionIndex currentIndex = loadIndex();
      final InstalledExtensionIndex nextIndex = currentIndex
          .withoutExtension(record.extensionId)
          .withRecord(record);
      if (packageDirectory.existsSync()) {
        packageDirectory.deleteSync(recursive: true);
      }
      stagingDirectory.renameSync(packageDirectory.path);
      _writeIndexAtomically(nextIndex);
      _deleteSupersededPackageDirectories(nextIndex);
      return record;
    } on Object {
      if (stagingDirectory.existsSync()) {
        stagingDirectory.deleteSync(recursive: true);
      }
      rethrow;
    }
  }

  /// Removes an installed extension package by extension id.
  Future<void> uninstallExtension(String extensionId) async {
    final InstalledExtensionIndex currentIndex = loadIndex();
    final List<InstalledExtensionRecord> removed = currentIndex.records
        .where((InstalledExtensionRecord record) {
          return record.extensionId == extensionId;
        })
        .toList(growable: false);
    final InstalledExtensionIndex nextIndex = currentIndex.withoutExtension(
      extensionId,
    );
    _writeIndexAtomically(nextIndex);
    for (final InstalledExtensionRecord record in removed) {
      final Directory packageDirectory = Directory(record.packageRootPath);
      if (packageDirectory.existsSync()) {
        packageDirectory.deleteSync(recursive: true);
      }
    }
  }

  /// Loads installed extension packages and diagnostics.
  ExtensionDiscoveryResult discoverInstalledPackages({
    required Set<String> reservedExtensionIds,
  }) {
    final _LoadedInstalledExtensionIndex loadedIndex =
        _loadIndexWithDiagnostics();
    final InstalledExtensionIndex index = loadedIndex.index;
    final List<ExtensionDiagnostic> diagnostics = <ExtensionDiagnostic>[
      ...loadedIndex.diagnostics,
    ];
    final List<ExtensionPackageManifest> packages =
        <ExtensionPackageManifest>[];
    for (final InstalledExtensionRecord record in index.selectedRecords) {
      if (reservedExtensionIds.contains(record.extensionId)) {
        diagnostics.add(
          ExtensionDiagnostic(
            extensionId: record.extensionId,
            packageName: record.packageName,
            level: ExtensionDiagnosticLevel.warning,
            reason: 'installed-extension-reserved-id-shadowed',
            message:
                'Installed extension id is now reserved by bundled app resources.',
          ),
        );
        continue;
      }
      final File packageJson = File(
        '${record.packageRootPath}${Platform.pathSeparator}package.json',
      );
      try {
        final ExtensionPackageManifest package =
            ExtensionPackageManifest.fromJsonString(
              packageJson.readAsStringSync(),
              packageRootPath: record.packageRootPath,
              sourceKind: ExtensionPackageSourceKind.installed,
              installId: record.installId,
            );
        if (package.moduNote.id != record.extensionId) {
          diagnostics.add(
            ExtensionDiagnostic(
              extensionId: record.extensionId,
              packageName: record.packageName,
              level: ExtensionDiagnosticLevel.error,
              reason: 'installed-extension-id-mismatch',
              message: 'Installed extension index does not match package id.',
            ),
          );
          continue;
        }
        packages.add(package);
      } on Object {
        diagnostics.add(
          ExtensionDiagnostic(
            extensionId: record.extensionId,
            packageName: record.packageName,
            level: ExtensionDiagnosticLevel.error,
            reason: 'invalid-installed-extension-package',
            message: 'Installed extension package could not be loaded.',
          ),
        );
      }
    }
    for (final InstalledExtensionRecord shadowed in index.shadowedRecords) {
      diagnostics.add(
        ExtensionDiagnostic(
          extensionId: shadowed.extensionId,
          packageName: shadowed.packageName,
          level: ExtensionDiagnosticLevel.warning,
          reason: 'duplicate-installed-extension-shadowed',
          message: 'Duplicate installed extension package was shadowed.',
        ),
      );
    }
    return ExtensionDiscoveryResult(
      extensions: List<ExtensionPackageManifest>.unmodifiable(packages),
      diagnostics: List<ExtensionDiagnostic>.unmodifiable(diagnostics),
    );
  }

  /// Loads the installed extension index from disk.
  InstalledExtensionIndex loadIndex() {
    return _loadIndexWithDiagnostics().index;
  }

  _LoadedInstalledExtensionIndex _loadIndexWithDiagnostics() {
    try {
      if (!indexFile.existsSync()) {
        return const _LoadedInstalledExtensionIndex(
          index: InstalledExtensionIndex(records: <InstalledExtensionRecord>[]),
          diagnostics: <ExtensionDiagnostic>[],
        );
      }
      return _LoadedInstalledExtensionIndex(
        index: _readIndexFile(indexFile),
        diagnostics: const <ExtensionDiagnostic>[],
      );
    } on Object {
      try {
        if (!indexBackupFile.existsSync()) {
          return const _LoadedInstalledExtensionIndex(
            index: InstalledExtensionIndex(
              records: <InstalledExtensionRecord>[],
            ),
            diagnostics: <ExtensionDiagnostic>[
              ExtensionDiagnostic(
                extensionId: 'unknown',
                level: ExtensionDiagnosticLevel.error,
                reason: 'installed-extension-index-unreadable',
                message: 'Installed extension index could not be loaded.',
              ),
            ],
          );
        }
        final InstalledExtensionIndex recovered = _readIndexFile(
          indexBackupFile,
        );
        indexBackupFile.copySync(indexFile.path);
        return _LoadedInstalledExtensionIndex(
          index: recovered,
          diagnostics: const <ExtensionDiagnostic>[
            ExtensionDiagnostic(
              extensionId: 'unknown',
              level: ExtensionDiagnosticLevel.warning,
              reason: 'installed-extension-index-recovered',
              message: 'Installed extension index was recovered from backup.',
            ),
          ],
        );
      } on Object {
        return const _LoadedInstalledExtensionIndex(
          index: InstalledExtensionIndex(records: <InstalledExtensionRecord>[]),
          diagnostics: <ExtensionDiagnostic>[
            ExtensionDiagnostic(
              extensionId: 'unknown',
              level: ExtensionDiagnosticLevel.error,
              reason: 'installed-extension-index-unrecoverable',
              message: 'Installed extension index could not be recovered.',
            ),
          ],
        );
      }
    }
  }

  void _writeIndexAtomically(InstalledExtensionIndex index) {
    rootDirectory.createSync(recursive: true);
    final File temporaryFile = File('${indexFile.path}.tmp');
    final File backupFile = indexBackupFile;
    temporaryFile.writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert(index.toJson())}\n',
    );
    if (indexFile.existsSync()) {
      indexFile.copySync(backupFile.path);
    } else if (backupFile.existsSync()) {
      backupFile.deleteSync();
    }
    try {
      _replaceIndexFile(temporaryFile, indexFile);
      if (backupFile.existsSync()) {
        backupFile.deleteSync();
      }
    } on Object {
      if (backupFile.existsSync()) {
        backupFile.copySync(indexFile.path);
      }
      rethrow;
    } finally {
      if (temporaryFile.existsSync()) {
        temporaryFile.deleteSync();
      }
    }
  }

  void _deleteSupersededPackageDirectories(InstalledExtensionIndex index) {
    if (!packagesDirectory.existsSync()) {
      return;
    }
    final Set<String> retainedInstallIds = <String>{
      for (final InstalledExtensionRecord record in index.records)
        record.installId,
    };
    for (final FileSystemEntity entity in packagesDirectory.listSync()) {
      if (entity is! Directory) {
        continue;
      }
      final String installId = path.basename(entity.path);
      if (!retainedInstallIds.contains(installId)) {
        entity.deleteSync(recursive: true);
      }
    }
  }
}

/// User decision required for one install plan.
enum InstalledExtensionInstallDecision {
  /// Brand-new extension install.
  install,

  /// Higher SemVer package update.
  update,

  /// Same SemVer precedence but different content digest.
  replaceSameVersion;

  /// Whether user confirmation is required before commit.
  bool get requiresConfirmation {
    return true;
  }
}

/// Prepared user-installed extension package awaiting confirmation.
class InstalledExtensionInstallPlan {
  /// Creates a prepared install plan.
  const InstalledExtensionInstallPlan({
    required this.package,
    required this.entries,
    required this.sourceFilename,
    required this.contentDigest,
    required this.installId,
    required this.installedAt,
    required this.decision,
    this.existingRecord,
    this.existingPackage,
  });

  /// Parsed package manifest.
  final ExtensionPackageManifest package;

  /// Validated archive entries keyed by package-relative path.
  final Map<String, Uint8List> entries;

  /// User-selected archive filename.
  final String sourceFilename;

  /// SHA-256 digest of archive bytes.
  final String contentDigest;

  /// Stable install id assigned to this package.
  final String installId;

  /// Installation timestamp.
  final DateTime installedAt;

  /// Install/update/replacement decision.
  final InstalledExtensionInstallDecision decision;

  /// Existing package for this extension id, when present.
  final InstalledExtensionRecord? existingRecord;

  /// Parsed existing package for capability comparison, when readable.
  final ExtensionPackageManifest? existingPackage;

  /// Capabilities newly requested by the imported package.
  Set<String> get addedCapabilities {
    final Set<String>? existingCapabilities =
        existingPackage?.moduNote.capabilities.values;
    if (existingCapabilities == null) {
      return const <String>{};
    }
    return Set<String>.unmodifiable(
      package.moduNote.capabilities.values.where((String capability) {
        return !existingCapabilities.contains(capability);
      }),
    );
  }

  /// Capabilities present in the existing package but absent in the import.
  Set<String> get removedCapabilities {
    final Set<String>? existingCapabilities =
        existingPackage?.moduNote.capabilities.values;
    if (existingCapabilities == null) {
      return const <String>{};
    }
    final Set<String> nextCapabilities = package.moduNote.capabilities.values;
    return Set<String>.unmodifiable(
      existingCapabilities.where((String capability) {
        return !nextCapabilities.contains(capability);
      }),
    );
  }
}

/// One installed extension index record.
class InstalledExtensionRecord {
  /// Creates an installed extension record.
  const InstalledExtensionRecord({
    required this.extensionId,
    required this.packageName,
    required this.packageVersion,
    required this.installId,
    required this.contentDigest,
    required this.sourceFilename,
    required this.installedAt,
    required this.packageRootPath,
  });

  /// Stable extension id.
  final String extensionId;

  /// npm package name.
  final String packageName;

  /// npm package version.
  final String packageVersion;

  /// Stable install id.
  final String installId;

  /// SHA-256 digest of source archive bytes.
  final String contentDigest;

  /// Original source filename.
  final String sourceFilename;

  /// Confirmed install time.
  final DateTime installedAt;

  /// App-owned package root path.
  final String packageRootPath;

  /// Parsed SemVer package version.
  ExtensionSemVer get semVer {
    return ExtensionSemVer.parse(packageVersion);
  }

  /// Parses an installed extension record from JSON.
  factory InstalledExtensionRecord.fromJson(Map<String, Object?> json) {
    return InstalledExtensionRecord(
      extensionId: _requiredString(json, 'extensionId'),
      packageName: _requiredString(json, 'packageName'),
      packageVersion: _requiredString(json, 'packageVersion'),
      installId: _requiredString(json, 'installId'),
      contentDigest: _requiredString(json, 'contentDigest'),
      sourceFilename: _requiredString(json, 'sourceFilename'),
      installedAt: DateTime.parse(_requiredString(json, 'installedAt')),
      packageRootPath: _requiredString(json, 'packageRootPath'),
    );
  }

  /// Serializes this record to JSON.
  Map<String, Object?> toJson() {
    return <String, Object?>{
      'extensionId': extensionId,
      'packageName': packageName,
      'packageVersion': packageVersion,
      'installId': installId,
      'contentDigest': contentDigest,
      'sourceFilename': sourceFilename,
      'installedAt': installedAt.toUtc().toIso8601String(),
      'packageRootPath': packageRootPath,
    };
  }
}

/// Installed extension index.
class InstalledExtensionIndex {
  /// Creates an installed extension index.
  const InstalledExtensionIndex({required this.records});

  /// Installed package records.
  final List<InstalledExtensionRecord> records;

  /// Parses an index from JSON.
  factory InstalledExtensionIndex.fromJson(Map<String, Object?> json) {
    final Object? rawRecords = json['records'];
    if (rawRecords is! List) {
      return const InstalledExtensionIndex(
        records: <InstalledExtensionRecord>[],
      );
    }
    return InstalledExtensionIndex(
      records: List<InstalledExtensionRecord>.unmodifiable(
        rawRecords.whereType<Map>().map((Map<dynamic, dynamic> item) {
          return InstalledExtensionRecord.fromJson(_objectMap(item));
        }),
      ),
    );
  }

  /// Selected records after duplicate installed package resolution.
  List<InstalledExtensionRecord> get selectedRecords {
    final Map<String, InstalledExtensionRecord> selected =
        <String, InstalledExtensionRecord>{};
    for (final InstalledExtensionRecord record in records) {
      final InstalledExtensionRecord? current = selected[record.extensionId];
      if (current == null || _compareInstalledRecords(record, current) > 0) {
        selected[record.extensionId] = record;
      }
    }
    return List<InstalledExtensionRecord>.unmodifiable(selected.values);
  }

  /// Non-selected duplicate installed records.
  List<InstalledExtensionRecord> get shadowedRecords {
    final Set<String> selectedInstallIds = <String>{
      for (final InstalledExtensionRecord record in selectedRecords)
        record.installId,
    };
    return List<InstalledExtensionRecord>.unmodifiable(
      records.where((InstalledExtensionRecord record) {
        return !selectedInstallIds.contains(record.installId);
      }),
    );
  }

  /// Returns selected record for [extensionId], if present.
  InstalledExtensionRecord? selectedRecordForExtension(String extensionId) {
    for (final InstalledExtensionRecord record in selectedRecords) {
      if (record.extensionId == extensionId) {
        return record;
      }
    }
    return null;
  }

  /// Returns a copy with all records for [extensionId] removed.
  InstalledExtensionIndex withoutExtension(String extensionId) {
    return InstalledExtensionIndex(
      records: List<InstalledExtensionRecord>.unmodifiable(
        records.where((InstalledExtensionRecord record) {
          return record.extensionId != extensionId;
        }),
      ),
    );
  }

  /// Returns a copy with [record] appended.
  InstalledExtensionIndex withRecord(InstalledExtensionRecord record) {
    return InstalledExtensionIndex(
      records: List<InstalledExtensionRecord>.unmodifiable(
        <InstalledExtensionRecord>[...records, record],
      ),
    );
  }

  /// Serializes this index to JSON.
  Map<String, Object?> toJson() {
    return <String, Object?>{
      'schemaVersion': installedExtensionIndexSchemaVersion,
      'records': <Object?>[
        for (final InstalledExtensionRecord record in records) record.toJson(),
      ],
    };
  }
}

/// Error raised by installed extension validation or persistence.
class InstalledExtensionStoreException implements Exception {
  /// Creates an installed extension store exception.
  const InstalledExtensionStoreException({
    required this.reason,
    required this.message,
    this.extensionId = 'unknown',
  });

  /// Stable reason for tests and diagnostics.
  final String reason;

  /// Redacted human-readable message.
  final String message;

  /// Affected extension id, if known.
  final String extensionId;

  @override
  String toString() {
    return '$reason: $message';
  }
}

/// Validated extension archive contents.
class ValidatedExtensionArchive {
  /// Creates validated extension archive contents.
  const ValidatedExtensionArchive({
    required this.package,
    required this.entries,
    required this.sourceFilename,
    required this.contentDigest,
  });

  /// Parsed package manifest.
  final ExtensionPackageManifest package;

  /// Validated archive entries keyed by package-relative path.
  final Map<String, Uint8List> entries;

  /// User-selected archive filename.
  final String sourceFilename;

  /// SHA-256 digest of the source archive bytes.
  final String contentDigest;
}

class _LoadedInstalledExtensionIndex {
  const _LoadedInstalledExtensionIndex({
    required this.index,
    required this.diagnostics,
  });

  final InstalledExtensionIndex index;
  final List<ExtensionDiagnostic> diagnostics;
}

/// Validates an extension archive and returns normalized entries.
ValidatedExtensionArchive validateExtensionArchive({
  required List<int> archiveBytes,
  required String sourceFilename,
}) {
  final String digest = sha256.convert(archiveBytes).toString();
  final Archive archive;
  try {
    archive = ZipDecoder().decodeBytes(archiveBytes, verify: true);
  } on Object {
    throw const InstalledExtensionStoreException(
      reason: 'invalid-extension-archive',
      message: 'Extension archive could not be decoded.',
    );
  }
  final Map<String, Uint8List> entries = <String, Uint8List>{};
  int totalUncompressedSize = 0;
  for (final ArchiveFile entry in archive.files) {
    final String normalizedPath = _normalizeArchiveEntryName(
      entry.isDirectory ? _stripTrailingArchiveSlash(entry.name) : entry.name,
    );
    if (entry.isDirectory) {
      continue;
    }
    if (entry.isSymbolicLink) {
      throw const InstalledExtensionStoreException(
        reason: 'unsupported-archive-entry',
        message: 'Extension archive contains an unsupported entry.',
      );
    }
    if (entry.compression != null &&
        entry.compression != CompressionType.none &&
        entry.compression != CompressionType.deflate) {
      throw const InstalledExtensionStoreException(
        reason: 'unsupported-archive-compression',
        message: 'Extension archive uses unsupported compression.',
      );
    }
    if (entries.containsKey(normalizedPath)) {
      throw const InstalledExtensionStoreException(
        reason: 'duplicate-archive-entry',
        message: 'Extension archive contains duplicate entries.',
      );
    }
    if (entry.size > _maxArchiveEntryBytes) {
      throw const InstalledExtensionStoreException(
        reason: 'archive-entry-too-large',
        message: 'Extension archive entry exceeds the size limit.',
      );
    }
    totalUncompressedSize += entry.size;
    if (totalUncompressedSize > _maxArchiveBytes) {
      throw const InstalledExtensionStoreException(
        reason: 'archive-too-large',
        message: 'Extension archive exceeds the size limit.',
      );
    }
    final Uint8List? bytes = entry.readBytes();
    if (bytes == null) {
      throw const InstalledExtensionStoreException(
        reason: 'unreadable-archive-entry',
        message: 'Extension archive entry could not be read.',
      );
    }
    entries[normalizedPath] = bytes;
  }
  final Uint8List? packageJsonBytes = entries['package.json'];
  if (packageJsonBytes == null || packageJsonBytes.isEmpty) {
    throw const InstalledExtensionStoreException(
      reason: 'missing-package-json',
      message: 'Extension archive is missing package.json.',
    );
  }
  if (packageJsonBytes.length > _maxManifestBytes) {
    throw const InstalledExtensionStoreException(
      reason: 'manifest-too-large',
      message: 'Extension archive manifest exceeds the size limit.',
    );
  }
  final ExtensionPackageManifest package =
      ExtensionPackageManifest.fromJsonString(utf8.decode(packageJsonBytes));
  if (!ExtensionSemVer.isValid(package.packageVersion)) {
    throw InstalledExtensionStoreException(
      reason: 'invalid-extension-version',
      message: 'Installed extension version must be strict SemVer 2.0.0.',
      extensionId: package.moduNote.id,
    );
  }
  for (final ExtensionPanelContribution panel
      in package.moduNote.contributes.panels) {
    final Uint8List? htmlBytes = entries[panel.html];
    if (htmlBytes == null) {
      throw InstalledExtensionStoreException(
        reason: 'missing-html-asset',
        message: 'Extension archive is missing a declared HTML asset.',
        extensionId: package.moduNote.id,
      );
    }
    if (htmlBytes.length > _maxHtmlBytes) {
      throw InstalledExtensionStoreException(
        reason: 'html-asset-too-large',
        message: 'Extension HTML asset exceeds the size limit.',
        extensionId: package.moduNote.id,
      );
    }
  }
  return ValidatedExtensionArchive(
    package: package,
    entries: Map<String, Uint8List>.unmodifiable(entries),
    sourceFilename: sourceFilename,
    contentDigest: digest,
  );
}

/// Creates a deterministic extension archive from [packageRoot].
Uint8List createExtensionArchiveBytes(Directory packageRoot) {
  final List<File> files =
      packageRoot
          .listSync(recursive: true)
          .whereType<File>()
          .toList(growable: false)
        ..sort((File left, File right) => left.path.compareTo(right.path));
  final Archive archive = Archive();
  for (final File file in files) {
    final String relativePath = path.posix.normalize(
      path.relative(file.path, from: packageRoot.path).replaceAll(r'\', '/'),
    );
    final ArchiveFile archiveFile = ArchiveFile.bytes(
      relativePath,
      file.readAsBytesSync(),
    );
    archiveFile.lastModTime = DateTime.utc(1980).millisecondsSinceEpoch ~/ 1000;
    archiveFile.compression = CompressionType.deflate;
    archive.add(archiveFile);
  }
  return ZipEncoder().encodeBytes(archive, modified: DateTime.utc(1980));
}

InstalledExtensionInstallDecision _installDecision({
  required ValidatedExtensionArchive archive,
  required InstalledExtensionRecord? existing,
}) {
  if (existing == null) {
    return InstalledExtensionInstallDecision.install;
  }
  final int versionComparison = ExtensionSemVer.parse(
    archive.package.packageVersion,
  ).compareTo(existing.semVer);
  if (versionComparison < 0) {
    throw InstalledExtensionStoreException(
      reason: 'extension-downgrade-rejected',
      message: 'Installed extension package version is lower than existing.',
      extensionId: archive.package.moduNote.id,
    );
  }
  if (versionComparison == 0) {
    if (archive.contentDigest == existing.contentDigest) {
      return InstalledExtensionInstallDecision.replaceSameVersion;
    }
    return InstalledExtensionInstallDecision.replaceSameVersion;
  }
  return InstalledExtensionInstallDecision.update;
}

void _writeArchiveEntries(
  Map<String, Uint8List> entries,
  Directory packageDirectory,
) {
  for (final MapEntry<String, Uint8List> entry in entries.entries) {
    final File destination = File(
      path.joinAll(<String>[packageDirectory.path, ...entry.key.split('/')]),
    );
    destination.parent.createSync(recursive: true);
    destination.writeAsBytesSync(entry.value);
  }
}

int _compareInstalledRecords(
  InstalledExtensionRecord left,
  InstalledExtensionRecord right,
) {
  final int versionComparison = left.semVer.compareTo(right.semVer);
  if (versionComparison != 0) {
    return versionComparison;
  }
  final int timeComparison = left.installedAt.compareTo(right.installedAt);
  if (timeComparison != 0) {
    return timeComparison;
  }
  return left.installId.compareTo(right.installId);
}

String _normalizeArchiveEntryName(String name) {
  if (name.contains(r'\') || name.contains('\u0000') || name.contains(':')) {
    throw const InstalledExtensionStoreException(
      reason: 'unsafe-archive-path',
      message: 'Extension archive contains an unsafe path.',
    );
  }
  final List<String> rawSegments = name.split('/');
  if (rawSegments.any((String segment) {
    return segment.isEmpty || segment == '.' || segment == '..';
  })) {
    throw const InstalledExtensionStoreException(
      reason: 'unsafe-archive-path',
      message: 'Extension archive contains an unsafe path.',
    );
  }
  final String normalized = path.posix.normalize(name);
  if (normalized == '.' ||
      normalized.startsWith('/') ||
      normalized == '..' ||
      normalized.startsWith('../')) {
    throw const InstalledExtensionStoreException(
      reason: 'unsafe-archive-path',
      message: 'Extension archive contains an unsafe path.',
    );
  }
  return normalized;
}

String _stripTrailingArchiveSlash(String name) {
  String stripped = name;
  while (stripped.endsWith('/')) {
    stripped = stripped.substring(0, stripped.length - 1);
  }
  return stripped;
}

InstalledExtensionIndex _readIndexFile(File file) {
  final Object? decoded = jsonDecode(file.readAsStringSync());
  if (decoded is! Map) {
    throw const InstalledExtensionStoreException(
      reason: 'invalid-installed-extension-index',
      message: 'Installed extension index is invalid.',
    );
  }
  return InstalledExtensionIndex.fromJson(_objectMap(decoded));
}

ExtensionPackageManifest? _packageForRecord(InstalledExtensionRecord record) {
  final File packageJson = File(
    '${record.packageRootPath}${Platform.pathSeparator}package.json',
  );
  try {
    return ExtensionPackageManifest.fromJsonString(
      packageJson.readAsStringSync(),
      packageRootPath: record.packageRootPath,
      sourceKind: ExtensionPackageSourceKind.installed,
      installId: record.installId,
    );
  } on Object {
    return null;
  }
}

void _replaceIndexFile(File source, File destination) {
  try {
    source.renameSync(destination.path);
  } on FileSystemException {
    if (destination.existsSync()) {
      destination.deleteSync();
    }
    source.renameSync(destination.path);
  }
}

String _newInstallId(DateTime timestamp) {
  return '${timestamp.microsecondsSinceEpoch.toRadixString(36)}'
      '-${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';
}

Map<String, Object?> _objectMap(Object? value) {
  if (value is! Map) {
    return const <String, Object?>{};
  }
  return <String, Object?>{
    for (final MapEntry<dynamic, dynamic> entry in value.entries)
      if (entry.key is String) entry.key as String: entry.value,
  };
}

String _requiredString(Map<String, Object?> json, String field) {
  final Object? value = json[field];
  if (value is String && value.isNotEmpty) {
    return value;
  }
  throw InstalledExtensionStoreException(
    reason: 'invalid-installed-extension-index',
    message: 'Installed extension index is invalid.',
  );
}

const int _maxArchiveBytes = 10 * 1024 * 1024;
const int _maxArchiveEntryBytes = 5 * 1024 * 1024;
const int _maxManifestBytes = 256 * 1024;
const int _maxHtmlBytes = 2 * 1024 * 1024;
