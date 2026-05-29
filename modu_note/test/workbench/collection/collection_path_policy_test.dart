import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/workbench/collection/collection_path_policy.dart';

void main() {
  group('CollectionPathPolicy', () {
    const CollectionPathPolicy policy = CollectionPathPolicy();

    test('normalizes valid relative paths', () {
      final CollectionRelativePath path = policy.validateRelativePath(
        r'Courses\Algorithms.mnote',
      );

      expect(path.value, 'Courses/Algorithms.mnote');
      expect(path.basename, 'Algorithms.mnote');
    });

    test('rejects path traversal and absolute paths', () {
      expect(
        () => policy.validateRelativePath('../secret.mnote'),
        throwsA(isA<CollectionPathException>()),
      );
      expect(
        () => policy.validateRelativePath('/tmp/secret.mnote'),
        throwsA(isA<CollectionPathException>()),
      );
      expect(
        () => policy.validateRelativePath(r'C:\tmp\secret.mnote'),
        throwsA(isA<CollectionPathException>()),
      );
    });

    test('rejects metadata paths unless explicitly allowed', () {
      expect(
        () => policy.validateRelativePath('.modu_note/manifest.json'),
        throwsA(
          isA<CollectionPathException>().having(
            (CollectionPathException error) => error.code,
            'code',
            'metadata-path',
          ),
        ),
      );

      final CollectionRelativePath path = policy.validateRelativePath(
        '.modu_note/manifest.json',
        allowMetadataPath: true,
      );
      expect(path.isMetadataPath, isTrue);
    });

    test('allocates safe filenames with deterministic duplicate suffixes', () {
      final String filename = policy.allocateSafeFilename(
        title: ' CON: Algorithms? ',
        extension: '.mnote',
        existingNames: <String>{'CON Algorithms.mnote'},
      );

      expect(filename, 'CON Algorithms (2).mnote');
    });

    test('uses fallback filename when title has no usable characters', () {
      final String filename = policy.allocateSafeFilename(
        title: ' /:*? ',
        extension: 'mnote',
        existingNames: const <String>{},
      );

      expect(filename, 'Untitled.mnote');
    });
  });
}
