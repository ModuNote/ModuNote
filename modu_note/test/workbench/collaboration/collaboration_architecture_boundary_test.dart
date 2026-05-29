import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('collaboration architecture boundaries', () {
    test('keeps flutter_webrtc isolated to the concrete transport adapter', () {
      final List<File> dartFiles = _dartFiles(
        Directory('lib/workbench/collaboration'),
      );
      final List<String> offenders = <String>[];

      for (final File file in dartFiles) {
        if (file.path.endsWith('webrtc_peer_transport.dart')) {
          continue;
        }
        if (file.readAsStringSync().contains("package:flutter_webrtc")) {
          offenders.add(file.path);
        }
      }

      expect(offenders, isEmpty);
    });

    test(
      'keeps editor_core independent from workbench and network adapters',
      () {
        final List<File> dartFiles = _dartFiles(Directory('lib/editor_core'));
        final List<String> offenders = <String>[];

        for (final File file in dartFiles) {
          final String source = file.readAsStringSync();
          if (source.contains("package:modu_note/workbench") ||
              source.contains("package:flutter_webrtc") ||
              source.contains("dart:io")) {
            offenders.add(file.path);
          }
        }

        expect(offenders, isEmpty);
      },
    );

    test('keeps chat state out of local collection persistence', () {
      final List<File> dartFiles = _dartFiles(
        Directory('lib/workbench/collection'),
      );
      final List<String> offenders = <String>[];

      for (final File file in dartFiles) {
        final String source = file.readAsStringSync();
        if (source.contains('CollaborationChat') ||
            source.contains('collaboration_chat')) {
          offenders.add(file.path);
        }
      }

      expect(offenders, isEmpty);
    });
  });
}

List<File> _dartFiles(Directory directory) {
  return directory
      .listSync(recursive: true)
      .whereType<File>()
      .where((File file) => file.path.endsWith('.dart'))
      .toList(growable: false);
}
