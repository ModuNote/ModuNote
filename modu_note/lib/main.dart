import 'package:flutter/widgets.dart';
import 'package:modu_note/app/app.dart';
import 'package:modu_note/workbench/collection/collection_bootstrap.dart';
import 'package:modu_note/workbench/collection/local_collection_repository.dart';

/// Boots the ModuNote application.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final LocalCollectionRepository collectionRepository =
      await createDefaultLocalCollectionRepository();
  runApp(ModuNoteApp(collectionRepository: collectionRepository));
}
