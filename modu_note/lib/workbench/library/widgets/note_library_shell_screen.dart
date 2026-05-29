import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:modu_note/workbench/library/library_bloc.dart';
import 'package:modu_note/workbench/library/library_event.dart';
import 'package:modu_note/workbench/library/library_models.dart';
import 'package:modu_note/workbench/library/library_state.dart';
import 'package:modu_note/workbench/library/widgets/library_note_editor_page.dart';
import 'package:modu_note/workbench/library/widgets/library_visual_tokens.dart';
import 'package:modu_note/workbench/library/widgets/note_creation_fab.dart';
import 'package:modu_note/workbench/library/widgets/note_library_main_pane.dart';
import 'package:modu_note/workbench/library/widgets/note_library_sidebar.dart';
import 'package:modu_note/workbench/workspace/workspace_session_factory.dart';

/// Root library-first home screen for the ModuNote app shell.
class NoteLibraryShellScreen extends StatefulWidget {
  /// Creates the library-first shell screen.
  const NoteLibraryShellScreen({
    required this.workspaceSessionFactory,
    super.key,
  });

  /// Workspace-session factory used when the user opens a note.
  final WorkspaceSessionFactory workspaceSessionFactory;

  @override
  State<NoteLibraryShellScreen> createState() => _NoteLibraryShellScreenState();
}

class _NoteLibraryShellScreenState extends State<NoteLibraryShellScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  int? _navigationInFlight;

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: <BlocListener<LibraryBloc, LibraryState>>[
        BlocListener<LibraryBloc, LibraryState>(
          listenWhen: (LibraryState previous, LibraryState current) {
            return previous.navigationRequest?.sequence !=
                current.navigationRequest?.sequence;
          },
          listener: (BuildContext context, LibraryState state) {
            _handleNavigationRequest(context, state);
          },
        ),
        BlocListener<LibraryBloc, LibraryState>(
          listenWhen: (LibraryState previous, LibraryState current) {
            final int previousTrashCount =
                previous.trashedFolderIds.length +
                previous.trashedNoteIds.length;
            final int currentTrashCount =
                current.trashedFolderIds.length + current.trashedNoteIds.length;
            return currentTrashCount > previousTrashCount;
          },
          listener: (BuildContext context, LibraryState state) {
            final ScaffoldMessengerState messenger = ScaffoldMessenger.of(
              context,
            );
            messenger
              ..hideCurrentSnackBar()
              ..showSnackBar(
                const SnackBar(
                  content: Text(
                    'Moved to Trash. Recovery lasts only until this app run ends.',
                  ),
                ),
              );
          },
        ),
      ],
      child: BlocBuilder<LibraryBloc, LibraryState>(
        builder: (BuildContext context, LibraryState state) {
          if (!state.isInteractive) {
            return _CollectionLifecycleScaffold(state: state);
          }

          return Theme(
            data: _themeForState(context),
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final bool isCompact = constraints.maxWidth < 960;
                final Widget sidebar = NoteLibrarySidebar(state: state);

                return Scaffold(
                  key: _scaffoldKey,
                  appBar: isCompact
                      ? AppBar(
                          leading: IconButton(
                            key: const Key('library-drawer-button'),
                            tooltip: 'Open library navigation',
                            onPressed: () {
                              _scaffoldKey.currentState?.openDrawer();
                            },
                            icon: const Icon(Icons.menu),
                          ),
                          title: Text(state.currentContainerTitle),
                          actions: <Widget>[
                            IconButton(
                              key: const Key('library-compact-search-button'),
                              tooltip: 'Search library',
                              onPressed: () {
                                context.read<LibraryBloc>().add(
                                  const LibrarySurfaceChanged(
                                    surface: LibrarySurface.search,
                                  ),
                                );
                              },
                              icon: const Icon(Icons.search),
                            ),
                          ],
                        )
                      : null,
                  drawer: isCompact
                      ? Drawer(
                          child: SafeArea(
                            child: Padding(
                              padding: const EdgeInsets.all(10),
                              child: sidebar,
                            ),
                          ),
                        )
                      : null,
                  floatingActionButton: NoteCreationFab(
                    defaultTemplate: state.settings.defaultTemplate,
                    onCreateFolderRequested: (String title) {
                      context.read<LibraryBloc>().add(
                        LibraryFolderCreatedRequested(title: title),
                      );
                    },
                    onCreateBlankNoteRequested: () {
                      context.read<LibraryBloc>().add(
                        const LibraryBlankNoteCreatedRequested(),
                      );
                    },
                    onCreateTemplateNoteRequested:
                        (
                          LibraryNoteTemplate template,
                          LibraryNoteCover? cover,
                        ) {
                          context.read<LibraryBloc>().add(
                            LibraryCustomNoteCreatedRequested(
                              template: template,
                              cover: cover,
                            ),
                          );
                        },
                  ),
                  body: DecoratedBox(
                    key: const Key('library-workbench-background'),
                    decoration: const BoxDecoration(
                      color: LibraryVisualTokens.workbench,
                    ),
                    child: SafeArea(
                      child: Padding(
                        padding: EdgeInsets.all(isCompact ? 12 : 18),
                        child: isCompact
                            ? NoteLibraryMainPane(state: state)
                            : Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  SizedBox(width: 300, child: sidebar),
                                  const SizedBox(width: 18),
                                  Expanded(
                                    child: NoteLibraryMainPane(state: state),
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }

  /// Builds a theme override from the scoped library settings.
  ThemeData _themeForState(BuildContext context) {
    return buildLibraryVisualTheme(Theme.of(context));
  }

  /// Pushes the dedicated library editor route for one navigation request.
  Future<void> _handleNavigationRequest(
    BuildContext context,
    LibraryState state,
  ) async {
    final LibraryNavigationRequest? request = state.navigationRequest;
    if (request == null || _navigationInFlight == request.sequence) {
      return;
    }
    _navigationInFlight = request.sequence;

    final LibraryNoteEntry? note = state.notesById[request.noteId];
    if (note == null) {
      context.read<LibraryBloc>().add(
        LibraryNavigationRequestConsumed(sequence: request.sequence),
      );
      _navigationInFlight = null;
      return;
    }

    await Navigator.of(context).push(
      LibraryNoteEditorPage.route(
        libraryBloc: context.read<LibraryBloc>(),
        noteId: note.id,
        noteTitle: note.title,
        restoreSnapshot: note.restoreSnapshot,
        workspaceSessionFactory: widget.workspaceSessionFactory,
      ),
    );
    if (!context.mounted) {
      return;
    }
    context.read<LibraryBloc>().add(
      LibraryNavigationRequestConsumed(sequence: request.sequence),
    );
    _navigationInFlight = null;
  }
}

class _CollectionLifecycleScaffold extends StatelessWidget {
  const _CollectionLifecycleScaffold({required this.state});

  final LibraryState state;

  @override
  Widget build(BuildContext context) {
    final bool isFailure =
        state.lifecycleStatus == LibraryLifecycleStatus.failure;
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (!isFailure)
                  const SizedBox.square(
                    dimension: 30,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                else
                  const Icon(Icons.error_outline, size: 34),
                const SizedBox(height: 16),
                Text(
                  isFailure ? 'Collection unavailable' : 'Opening Collection',
                  textAlign: TextAlign.center,
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text(
                  state.collectionStatusMessage ??
                      (isFailure
                          ? 'The Collection could not be opened.'
                          : 'Loading durable notes and folders.'),
                  textAlign: TextAlign.center,
                ),
                if (isFailure) ...<Widget>[
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    key: const Key('library-collection-retry-button'),
                    onPressed: () {
                      context.read<LibraryBloc>().add(
                        const LibraryCollectionRescanRequested(),
                      );
                    },
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
