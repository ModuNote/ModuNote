import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Verifies that source layer dependency boundaries remain intact.
void main() {
  test('editor_core does not import upper app layers or state libraries', () {
    final Directory editorCoreDirectory = Directory(
      '${Directory.current.path}/lib/editor_core',
    );
    final String editorCoreRootPath = editorCoreDirectory.absolute.path;
    final List<String> violations = <String>[];

    for (final FileSystemEntity entity in editorCoreDirectory.listSync(
      recursive: true,
    )) {
      if (entity is! File || !entity.path.endsWith('.dart')) {
        continue;
      }
      final String relativePath = entity.absolute.path.substring(
        editorCoreRootPath.length + 1,
      );
      final List<String> lines = entity.readAsLinesSync();

      for (int index = 0; index < lines.length; index += 1) {
        final String line = lines[index];
        final RegExpMatch? match = RegExp(
          '^\\s*import\\s+[\'"]([^\'"]+)[\'"]',
        ).firstMatch(line);
        if (match == null) {
          continue;
        }
        final String importPath = match.group(1)!;
        if (_isForbiddenPackageImport(importPath)) {
          violations.add(
            '$relativePath:${index + 1} imports forbidden package path '
            '$importPath',
          );
          continue;
        }
        if (_isRelativeImportOutsideEditorCore(
          sourceFile: entity,
          editorCoreRootPath: editorCoreRootPath,
          importPath: importPath,
        )) {
          violations.add(
            '$relativePath:${index + 1} escapes editor_core via $importPath',
          );
        }
      }
    }

    expect(violations, isEmpty, reason: violations.join('\n'));
  });

  test('contributions stay editor-agnostic and workbench-facing', () {
    final Directory contributionsDirectory = Directory(
      '${Directory.current.path}/lib/contributions',
    );
    final String contributionsRootPath = contributionsDirectory.absolute.path;
    final List<String> violations = <String>[];

    for (final FileSystemEntity entity in contributionsDirectory.listSync(
      recursive: true,
    )) {
      if (entity is! File || !entity.path.endsWith('.dart')) {
        continue;
      }
      final String relativePath = entity.absolute.path.substring(
        contributionsRootPath.length + 1,
      );
      final List<String> lines = entity.readAsLinesSync();

      for (int index = 0; index < lines.length; index += 1) {
        final String line = lines[index];
        final RegExpMatch? match = RegExp(
          '^\\s*import\\s+[\'"]([^\'"]+)[\'"]',
        ).firstMatch(line);
        if (match == null) {
          continue;
        }
        final String importPath = match.group(1)!;
        if (_isForbiddenContributionImport(importPath)) {
          violations.add(
            '$relativePath:${index + 1} imports forbidden package path '
            '$importPath',
          );
          continue;
        }
        if (_isRelativeImportOutsideDirectory(
          sourceFile: entity,
          rootPath: contributionsRootPath,
          importPath: importPath,
        )) {
          violations.add(
            '$relativePath:${index + 1} escapes contributions via '
            '$importPath',
          );
        }
      }
    }

    expect(violations, isEmpty, reason: violations.join('\n'));
  });

  test('panes imports stay confined to concrete layout adapters', () {
    final Directory projectDirectory = Directory.current;
    final List<String> violations = <String>[];
    final List<Directory> scannedDirectories = <Directory>[
      Directory('${projectDirectory.path}/lib'),
      Directory('${projectDirectory.path}/test'),
    ];

    for (final Directory directory in scannedDirectories) {
      for (final FileSystemEntity entity in directory.listSync(
        recursive: true,
      )) {
        if (entity is! File || !entity.path.endsWith('.dart')) {
          continue;
        }
        final String relativePath = entity.absolute.path.substring(
          projectDirectory.absolute.path.length + 1,
        );
        final List<String> lines = entity.readAsLinesSync();

        for (int index = 0; index < lines.length; index += 1) {
          final String line = lines[index];
          final RegExpMatch? match = RegExp(
            '^\\s*import\\s+[\'"]([^\'"]+)[\'"]',
          ).firstMatch(line);
          if (match == null) {
            continue;
          }
          final String importPath = match.group(1)!;
          if (!importPath.startsWith('package:panes/')) {
            continue;
          }
          if (!_isAllowedPanesImport(relativePath)) {
            violations.add(
              '$relativePath:${index + 1} imports panes outside the adapter '
              'boundary',
            );
          }
        }
      }
    }

    expect(violations, isEmpty, reason: violations.join('\n'));
  });

  test('concrete panes host imports stay behind the fixed layout facade', () {
    final Directory projectDirectory = Directory.current;
    final List<String> violations = <String>[];
    final List<Directory> scannedDirectories = <Directory>[
      Directory('${projectDirectory.path}/lib'),
      Directory('${projectDirectory.path}/test'),
    ];

    for (final Directory directory in scannedDirectories) {
      for (final FileSystemEntity entity in directory.listSync(
        recursive: true,
      )) {
        if (entity is! File || !entity.path.endsWith('.dart')) {
          continue;
        }
        final String relativePath = entity.absolute.path.substring(
          projectDirectory.absolute.path.length + 1,
        );
        final List<String> lines = entity.readAsLinesSync();

        for (int index = 0; index < lines.length; index += 1) {
          final String line = lines[index];
          final RegExpMatch? match = RegExp(
            '^\\s*import\\s+[\'"]([^\'"]+)[\'"]',
          ).firstMatch(line);
          if (match == null) {
            continue;
          }
          final String importPath = match.group(1)!;
          if (importPath !=
              'package:modu_note/workbench/layout/panes_workbench_layout_host.dart') {
            continue;
          }
          if (!_isAllowedConcretePanesHostImport(relativePath)) {
            violations.add(
              '$relativePath:${index + 1} imports the concrete panes host '
              'outside the fixed layout facade',
            );
          }
        }
      }
    }

    expect(violations, isEmpty, reason: violations.join('\n'));
  });

  test('docking imports are absent from active app and test code', () {
    final Directory projectDirectory = Directory.current;
    final List<String> violations = <String>[];
    final List<Directory> scannedDirectories = <Directory>[
      Directory('${projectDirectory.path}/lib'),
      Directory('${projectDirectory.path}/test'),
    ];

    for (final Directory directory in scannedDirectories) {
      for (final FileSystemEntity entity in directory.listSync(
        recursive: true,
      )) {
        if (entity is! File || !entity.path.endsWith('.dart')) {
          continue;
        }
        final String relativePath = entity.absolute.path.substring(
          projectDirectory.absolute.path.length + 1,
        );
        final List<String> lines = entity.readAsLinesSync();

        for (int index = 0; index < lines.length; index += 1) {
          final String line = lines[index];
          final RegExpMatch? match = RegExp(
            '^\\s*import\\s+[\'"]([^\'"]+)[\'"]',
          ).firstMatch(line);
          if (match == null) {
            continue;
          }
          final String importPath = match.group(1)!;
          if (importPath.startsWith('package:docking/')) {
            violations.add(
              '$relativePath:${index + 1} imports removed docking package '
              '$importPath',
            );
          }
        }
      }
    }

    expect(violations, isEmpty, reason: violations.join('\n'));
  });

  test('stale docking model names are absent from active workbench code', () {
    final Directory projectDirectory = Directory.current;
    final List<String> violations = <String>[];
    final List<Directory> scannedDirectories = <Directory>[
      Directory('${projectDirectory.path}/lib/workbench'),
      Directory('${projectDirectory.path}/test/workbench'),
    ];
    final List<String> staleNames = <String>[
      'Docking${'WorkbenchLayoutHost'}',
      'Workbench${'DockPanelState'}',
      'Workbench${'DockPanelArea'}',
      'dockable${'Panel'}',
      'open${'DockPanel'}',
    ];

    for (final Directory directory in scannedDirectories) {
      for (final FileSystemEntity entity in directory.listSync(
        recursive: true,
      )) {
        if (entity is! File || !entity.path.endsWith('.dart')) {
          continue;
        }
        final String relativePath = entity.absolute.path.substring(
          projectDirectory.absolute.path.length + 1,
        );
        final List<String> lines = entity.readAsLinesSync();

        for (int index = 0; index < lines.length; index += 1) {
          final String line = lines[index];
          for (final String staleName in staleNames) {
            if (line.contains(staleName)) {
              violations.add(
                '$relativePath:${index + 1} references stale docking model '
                'name $staleName',
              );
            }
          }
        }
      }
    }

    expect(violations, isEmpty, reason: violations.join('\n'));
  });

  test('runtime implementation imports stay out of core contracts', () {
    final Directory projectDirectory = Directory.current;
    final List<String> violations = <String>[];
    final List<Directory> scannedDirectories = <Directory>[
      Directory('${projectDirectory.path}/lib/editor_core'),
      Directory('${projectDirectory.path}/lib/contributions'),
      Directory('${projectDirectory.path}/lib/workbench/layout'),
    ];

    for (final Directory directory in scannedDirectories) {
      for (final FileSystemEntity entity in directory.listSync(
        recursive: true,
      )) {
        if (entity is! File || !entity.path.endsWith('.dart')) {
          continue;
        }
        final String relativePath = entity.absolute.path.substring(
          projectDirectory.absolute.path.length + 1,
        );
        final List<String> lines = entity.readAsLinesSync();

        for (int index = 0; index < lines.length; index += 1) {
          final String line = lines[index];
          final RegExpMatch? match = RegExp(
            '^\\s*import\\s+[\'"]([^\'"]+)[\'"]',
          ).firstMatch(line);
          if (match == null) {
            continue;
          }
          final String importPath = match.group(1)!;
          if (_isForbiddenRuntimeContractImport(importPath)) {
            violations.add(
              '$relativePath:${index + 1} imports runtime implementation '
              '$importPath',
            );
          }
        }
      }
    }

    expect(violations, isEmpty, reason: violations.join('\n'));
  });

  test('extension widget rendering dependencies stay in widget adapters', () {
    final Directory projectDirectory = Directory.current;
    final List<String> violations = <String>[];
    final List<Directory> scannedDirectories = <Directory>[
      Directory('${projectDirectory.path}/lib'),
      Directory('${projectDirectory.path}/test'),
    ];

    for (final Directory directory in scannedDirectories) {
      for (final FileSystemEntity entity in directory.listSync(
        recursive: true,
      )) {
        if (entity is! File || !entity.path.endsWith('.dart')) {
          continue;
        }
        final String relativePath = entity.absolute.path.substring(
          projectDirectory.absolute.path.length + 1,
        );
        final List<String> lines = entity.readAsLinesSync();

        for (int index = 0; index < lines.length; index += 1) {
          final RegExpMatch? match = RegExp(
            '^\\s*import\\s+[\'"]([^\'"]+)[\'"]',
          ).firstMatch(lines[index]);
          if (match == null) {
            continue;
          }
          final String importPath = match.group(1)!;
          if (_isConcreteHtmlRenderingImport(importPath) &&
              !_isAllowedExtensionWidgetAdapterPath(relativePath)) {
            violations.add(
              '$relativePath:${index + 1} imports concrete HTML rendering '
              'dependency $importPath outside extension widget adapters',
            );
          }
        }
      }
    }

    expect(violations, isEmpty, reason: violations.join('\n'));
  });

  test('workbench workspace widgets do not own extension widget internals', () {
    final Directory widgetsDirectory = Directory(
      '${Directory.current.path}/lib/workbench/workspace/widgets',
    );
    final String widgetsRootPath = widgetsDirectory.absolute.path;
    final List<String> violations = <String>[];

    for (final FileSystemEntity entity in widgetsDirectory.listSync(
      recursive: true,
    )) {
      if (entity is! File || !entity.path.endsWith('.dart')) {
        continue;
      }
      final String relativePath = entity.absolute.path.substring(
        widgetsRootPath.length + 1,
      );
      final List<String> lines = entity.readAsLinesSync();

      for (int index = 0; index < lines.length; index += 1) {
        final RegExpMatch? match = RegExp(
          '^\\s*import\\s+[\'"]([^\'"]+)[\'"]',
        ).firstMatch(lines[index]);
        if (match == null) {
          continue;
        }
        final String importPath = match.group(1)!;
        if (importPath.contains('/extensions/widgets/html_') ||
            (importPath.contains('/extensions/bridge/') &&
                !_isAllowedWorkspaceExtensionBridgeImport(importPath))) {
          violations.add(
            '$relativePath:${index + 1} imports extension widget internals '
            '$importPath',
          );
        }
      }
    }

    expect(violations, isEmpty, reason: violations.join('\n'));
  });
}

bool _isForbiddenPackageImport(String importPath) {
  return importPath.startsWith('package:modu_note/workbench/') ||
      importPath.startsWith('package:modu_note/app/') ||
      importPath.startsWith('package:modu_note/contributions/') ||
      importPath.startsWith('package:modu_note/extensions/') ||
      importPath.startsWith('package:modu_note/runtime_adapters/') ||
      importPath.startsWith('package:flutter_bloc/');
}

bool _isForbiddenContributionImport(String importPath) {
  return importPath.startsWith('package:modu_note/workbench/') ||
      importPath.startsWith('package:modu_note/app/') ||
      importPath.startsWith('package:modu_note/editor_core/') ||
      importPath.startsWith('package:modu_note/extensions/') ||
      importPath.startsWith('package:modu_note/runtime_adapters/') ||
      importPath.startsWith('package:flutter_bloc/');
}

bool _isAllowedPanesImport(String relativePath) {
  final String normalizedPath = relativePath.replaceAll('\\', '/');
  final bool isConcreteAdapter =
      normalizedPath.startsWith('lib/workbench/layout/panes_') &&
      normalizedPath.endsWith('.dart');
  final bool isFocusedAdapterTest =
      normalizedPath.startsWith('test/workbench/layout/') &&
      normalizedPath.contains('panes') &&
      normalizedPath.endsWith('_test.dart');
  return isConcreteAdapter || isFocusedAdapterTest;
}

bool _isAllowedConcretePanesHostImport(String relativePath) {
  final String normalizedPath = relativePath.replaceAll('\\', '/');
  final bool isFixedLayoutFacade =
      normalizedPath == 'lib/workbench/layout/fixed_workbench_layout_host.dart';
  final bool isFocusedAdapterTest =
      normalizedPath.startsWith('test/workbench/layout/') &&
      normalizedPath.contains('panes') &&
      normalizedPath.endsWith('_test.dart');
  return isFixedLayoutFacade || isFocusedAdapterTest;
}

bool _isForbiddenRuntimeContractImport(String importPath) {
  return importPath.startsWith('package:modu_note/workbench/runtime/') ||
      importPath.startsWith('dart:io') ||
      importPath.startsWith('package:json_rpc_2/');
}

bool _isConcreteHtmlRenderingImport(String importPath) {
  return importPath.startsWith('package:flutter_inappwebview/');
}

bool _isAllowedExtensionWidgetAdapterPath(String relativePath) {
  final String normalizedPath = relativePath.replaceAll('\\', '/');
  return normalizedPath.startsWith('lib/extensions/widgets/') ||
      normalizedPath.startsWith('test/extensions/widgets/');
}

bool _isAllowedWorkspaceExtensionBridgeImport(String importPath) {
  return importPath ==
      'package:modu_note/extensions/bridge/extension_external_handoff.dart';
}

bool _isRelativeImportOutsideEditorCore({
  required File sourceFile,
  required String editorCoreRootPath,
  required String importPath,
}) {
  if (!importPath.startsWith('.')) {
    return false;
  }

  return _isRelativeImportOutsideDirectory(
    sourceFile: sourceFile,
    rootPath: editorCoreRootPath,
    importPath: importPath,
  );
}

bool _isRelativeImportOutsideDirectory({
  required File sourceFile,
  required String rootPath,
  required String importPath,
}) {
  final Uri sourceUri = sourceFile.absolute.uri;
  final Uri resolvedUri = sourceUri.resolve(importPath);
  final String resolvedPath = File.fromUri(resolvedUri).absolute.path;
  final String normalizedRootPath = '$rootPath${Platform.pathSeparator}';

  return resolvedPath != rootPath &&
      !resolvedPath.startsWith(normalizedRootPath);
}
