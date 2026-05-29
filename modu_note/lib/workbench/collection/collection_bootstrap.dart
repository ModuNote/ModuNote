import 'dart:io';

import 'package:modu_note/workbench/collection/local_collection_repository.dart';
import 'package:path_provider/path_provider.dart';

/// Creates the default app-managed local Collection repository.
Future<LocalCollectionRepository>
createDefaultLocalCollectionRepository() async {
  final Directory documentsDirectory = await getApplicationDocumentsDirectory();
  final Directory collectionRoot = Directory(
    <String>[
      documentsDirectory.path,
      'ModuNote Collection',
    ].join(Platform.pathSeparator),
  );
  return LocalCollectionRepository(root: collectionRoot);
}
