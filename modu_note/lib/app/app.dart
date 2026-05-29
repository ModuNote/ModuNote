import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:modu_note/workbench/collection/collection_repository.dart';
import 'package:modu_note/workbench/library/library_bloc.dart';
import 'package:modu_note/workbench/library/library_event.dart';
import 'package:modu_note/workbench/library/widgets/note_library_shell_screen.dart';
import 'package:modu_note/workbench/library/widgets/library_visual_tokens.dart';
import 'package:modu_note/workbench/workspace/widgets/blank_note_workspace_screen.dart';
import 'package:modu_note/workbench/workspace/workspace_bloc.dart';
import 'package:modu_note/workbench/workspace/workspace_event.dart';
import 'package:modu_note/workbench/workspace/workspace_session_factory.dart';
import 'package:modu_note/workbench/workspace/workspace_session_handle.dart';

/// Root widget for the ModuNote application.
class ModuNoteApp extends StatelessWidget {
  /// Creates the root ModuNote widget.
  const ModuNoteApp({
    super.key,
    this.workspaceSessionFactory,
    this.initialSessionHandle,
    this.collectionRepository,
  });

  /// Optional workspace session factory used for app boot and later replacement.
  final WorkspaceSessionFactory? workspaceSessionFactory;

  /// Optional injected startup session used by tests or embedding surfaces.
  final WorkspaceSessionHandle? initialSessionHandle;

  /// Optional durable Collection repository used by the library shell.
  final CollectionRepository? collectionRepository;

  /// Builds the application shell and shared theme.
  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = ColorScheme.fromSeed(
      seedColor: LibraryVisualTokens.accent,
      brightness: Brightness.light,
    );
    final WorkspaceSessionFactory resolvedWorkspaceSessionFactory =
        workspaceSessionFactory ?? createDefaultWorkspaceSession;

    if (initialSessionHandle != null) {
      return BlocProvider<WorkspaceBloc>(
        create: (BuildContext context) {
          final WorkspaceBloc workspaceBloc = WorkspaceBloc(
            sessionFactory: resolvedWorkspaceSessionFactory,
            initialSessionHandle: initialSessionHandle,
          );
          workspaceBloc.add(const WorkspaceStarted());
          return workspaceBloc;
        },
        child: _buildMaterialApp(
          colorScheme: colorScheme,
          home: const BlankNoteWorkspaceScreen(),
        ),
      );
    }

    return MultiBlocProvider(
      providers: <BlocProvider<dynamic>>[
        BlocProvider<LibraryBloc>(
          create: (BuildContext context) {
            final LibraryBloc libraryBloc = LibraryBloc(
              collectionRepository: collectionRepository,
            );
            libraryBloc.add(const LibraryStarted());
            return libraryBloc;
          },
        ),
      ],
      child: _buildMaterialApp(
        colorScheme: colorScheme,
        home: NoteLibraryShellScreen(
          workspaceSessionFactory: resolvedWorkspaceSessionFactory,
        ),
      ),
    );
  }

  MaterialApp _buildMaterialApp({
    required ColorScheme colorScheme,
    required Widget home,
  }) {
    return MaterialApp(
      title: 'ModuNote',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: colorScheme,
        scaffoldBackgroundColor: LibraryVisualTokens.workbench,
        useMaterial3: true,
      ),
      home: home,
    );
  }
}
