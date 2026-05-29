import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:modu_note/editor_core/domain/entities/ink_eraser_mode.dart';
import 'package:modu_note/workbench/collection/collection_models.dart';
import 'package:modu_note/workbench/library/library_bloc.dart';
import 'package:modu_note/workbench/library/library_event.dart';
import 'package:modu_note/workbench/library/library_models.dart';
import 'package:modu_note/workbench/library/library_state.dart';
import 'package:modu_note/workbench/collaboration/widgets/library_join_collaboration_button.dart';
import 'package:modu_note/workbench/library/widgets/library_shell_panel.dart';
import 'package:modu_note/workbench/library/widgets/library_surface_components.dart';
import 'package:modu_note/workbench/library/widgets/library_visual_tokens.dart';

/// Main content pane rendered by the library-first home shell.
class NoteLibraryMainPane extends StatelessWidget {
  /// Creates the library main pane.
  const NoteLibraryMainPane({required this.state, super.key});

  /// Current library shell state.
  final LibraryState state;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        return SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 96),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (state.lifecycleStatus == LibraryLifecycleStatus.stale ||
                  state.collectionDiagnostics.isNotEmpty)
                _CollectionStatusBanner(state: state),
              if (state.lifecycleStatus == LibraryLifecycleStatus.stale ||
                  state.collectionDiagnostics.isNotEmpty)
                const SizedBox(height: 16),
              _buildSurfaceBody(context, constraints.maxWidth),
            ],
          ),
        );
      },
    );
  }

  /// Builds the currently selected surface body.
  Widget _buildSurfaceBody(BuildContext context, double width) {
    switch (state.activeSurface) {
      case LibrarySurface.home:
        return _HomeSurface(state: state, width: width);
      case LibrarySurface.quickAccess:
        return _QuickAccessSurface(state: state, width: width);
      case LibrarySurface.favorites:
        return _FavoritesSurface(state: state, width: width);
      case LibrarySurface.search:
        return _SearchSurface(state: state, width: width);
      case LibrarySurface.trash:
        return _TrashSurface(state: state, width: width);
      case LibrarySurface.settings:
        return _SettingsSurface(state: state);
    }
  }
}

class _CollectionStatusBanner extends StatelessWidget {
  const _CollectionStatusBanner({required this.state});

  final LibraryState state;

  @override
  Widget build(BuildContext context) {
    final CollectionDiagnostic? primaryDiagnostic =
        state.collectionDiagnostics.isEmpty
        ? null
        : state.collectionDiagnostics.first;
    final String title = state.lifecycleStatus == LibraryLifecycleStatus.stale
        ? 'Collection needs attention'
        : 'Collection diagnostics';
    final String message =
        state.collectionStatusMessage ??
        _messageForDiagnostic(primaryDiagnostic) ??
        'Some local files were skipped or recovered during the latest scan.';

    return LibraryShellPanel(
      key: const Key('library-collection-status-banner'),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      backgroundColor: const Color(0xFFFFF7EA),
      borderColor: const Color(0xFFE7C78F),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Icon(Icons.info_outline, color: Color(0xFF9D6416)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(message),
                if (primaryDiagnostic?.relativePath != null) ...<Widget>[
                  const SizedBox(height: 6),
                  Text(
                    primaryDiagnostic!.relativePath!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: LibraryVisualTokens.mutedInk,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          TextButton.icon(
            key: const Key('library-collection-rescan-button'),
            onPressed: () {
              context.read<LibraryBloc>().add(
                const LibraryCollectionRescanRequested(),
              );
            },
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Rescan'),
          ),
        ],
      ),
    );
  }
}

String? _messageForDiagnostic(CollectionDiagnostic? diagnostic) {
  if (diagnostic == null) {
    return null;
  }
  switch (diagnostic.code) {
    case 'malformed-note-skipped':
      return 'A malformed note file was skipped so the Collection can stay open.';
    case 'missing-attachment':
      return 'A note references an attachment file that could not be found.';
    case 'duplicate-note-id':
      return 'Two note files share the same durable note ID; one was skipped.';
    case 'path-rejected':
      return 'A local path was rejected because it is not safe for this Collection.';
    case 'symlink-skipped':
      return 'A symlink was skipped during the Collection scan.';
    default:
      return 'A recoverable Collection issue was reported during the latest scan.';
  }
}

class _HomeSurface extends StatelessWidget {
  const _HomeSurface({required this.state, required this.width});

  final LibraryState state;
  final double width;

  @override
  Widget build(BuildContext context) {
    final List<LibraryCollectionSection> sections = <LibraryCollectionSection>[
      if (state.visibleFolders.isNotEmpty)
        LibraryCollectionSection(
          id: 'home-folders',
          title: 'Folders',
          items: state.visibleFolders
              .map((LibraryFolderEntry folder) {
                return LibraryCollectionEntry.folder(
                  folder: folder,
                  itemCount: state.itemCountForFolder(folder.id),
                );
              })
              .toList(growable: false),
        ),
      if (state.visibleNotes.isNotEmpty)
        LibraryCollectionSection(
          id: 'home-notes',
          title: 'Notes',
          items: state.visibleNotes
              .map((LibraryNoteEntry note) {
                return LibraryCollectionEntry.note(
                  note: note,
                  parentFolderTitle: note.folderId == null
                      ? null
                      : state.foldersById[note.folderId]?.title,
                );
              })
              .toList(growable: false),
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          width: double.infinity,
          child: LibraryShellPanel(
            key: const Key('library-main-header'),
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
            child: _HomeHeader(state: state),
          ),
        ),
        const SizedBox(height: 18),
        if (state.currentFolderId == null && state.quickAccessNotes.isNotEmpty)
          _QuickAccessCarousel(state: state),
        if (state.currentFolderId == null && state.quickAccessNotes.isNotEmpty)
          const SizedBox(height: 22),
        if (sections.isEmpty)
          LibraryEmptyStatePanel(
            key: const Key('library-empty-state'),
            title: 'This folder is empty',
            message:
                'Create a folder or open a blank note from the lower-right '
                'action button to keep building the library.',
            icon: Icons.auto_stories_outlined,
          )
        else
          LibraryCollectionView(
            width: width,
            viewMode: state.viewMode,
            sections: sections,
            onEntrySelected: (LibraryCollectionEntry entry) {
              _handleEntrySelected(context, entry);
            },
            trailingActionBuilder:
                (BuildContext context, LibraryCollectionEntry entry) {
                  if (entry.isFolder) {
                    return _FolderEntryActions(
                      folderId: entry.id,
                      isFavorite: entry.isFavorite,
                    );
                  }
                  return _NoteEntryActions(
                    noteId: entry.id,
                    isFavorite: entry.isFavorite,
                  );
                },
          ),
      ],
    );
  }

  /// Opens a note or folder from the shared mixed-item projection.
  void _handleEntrySelected(
    BuildContext context,
    LibraryCollectionEntry entry,
  ) {
    final LibraryBloc libraryBloc = context.read<LibraryBloc>();
    if (entry.isFolder) {
      libraryBloc.add(LibraryFolderOpened(folderId: entry.id));
      return;
    }
    libraryBloc.add(LibraryNoteOpened(noteId: entry.id));
  }
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader({required this.state});

  final LibraryState state;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final LibraryBloc libraryBloc = context.read<LibraryBloc>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _buildTitleBlock(textTheme, libraryBloc),
        const SizedBox(height: 18),
        _buildActions(libraryBloc),
      ],
    );
  }

  /// Builds the title and breadcrumb area that expands with the header.
  Widget _buildTitleBlock(TextTheme textTheme, LibraryBloc libraryBloc) {
    return Column(
      key: const Key('library-header-title-block'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            TextButton.icon(
              key: const Key('library-breadcrumb-root'),
              onPressed: () {
                libraryBloc.add(const LibraryRootRequested());
              },
              icon: const Icon(Icons.home_outlined, size: 18),
              label: const Text('Library'),
            ),
            ...state.currentFolderPath.map((LibraryFolderEntry folder) {
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Icon(Icons.chevron_right, size: 18),
                  TextButton(
                    key: Key('library-breadcrumb-${folder.id}'),
                    onPressed: () {
                      libraryBloc.add(LibraryFolderOpened(folderId: folder.id));
                    },
                    child: Text(folder.title),
                  ),
                ],
              );
            }),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          state.currentContainerTitle,
          style: textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: 0,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '${state.visibleFolders.length} folders · '
          '${state.visibleNotes.length} notes',
          style: textTheme.bodyLarge?.copyWith(
            color: LibraryVisualTokens.mutedInk,
          ),
        ),
      ],
    );
  }

  /// Builds the header action cluster kept at the trailing edge on wide screens.
  Widget _buildActions(LibraryBloc libraryBloc) {
    return Wrap(
      key: const Key('library-header-actions'),
      spacing: 12,
      runSpacing: 12,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        const LibraryJoinCollaborationButton(),
        OutlinedButton.icon(
          key: const Key('library-header-search-button'),
          style: OutlinedButton.styleFrom(
            backgroundColor: LibraryVisualTokens.surfaceElevated,
          ),
          onPressed: () {
            libraryBloc.add(
              const LibrarySurfaceChanged(surface: LibrarySurface.search),
            );
          },
          icon: const Icon(Icons.search),
          label: const Text('Search'),
        ),
        _ViewModeButton(
          key: const Key('library-view-grid-button'),
          label: 'Grid',
          icon: Icons.grid_view_rounded,
          isActive: state.viewMode == LibraryViewMode.grid,
          onPressed: () {
            libraryBloc.add(
              const LibraryViewModeChanged(viewMode: LibraryViewMode.grid),
            );
          },
        ),
        _ViewModeButton(
          key: const Key('library-view-list-button'),
          label: 'List',
          icon: Icons.view_agenda_outlined,
          isActive: state.viewMode == LibraryViewMode.list,
          onPressed: () {
            libraryBloc.add(
              const LibraryViewModeChanged(viewMode: LibraryViewMode.list),
            );
          },
        ),
        DropdownMenu<LibrarySortOrder>(
          key: const Key('library-sort-dropdown'),
          initialSelection: state.sortOrder,
          label: const Text('Sort'),
          onSelected: (LibrarySortOrder? sortOrder) {
            if (sortOrder != null) {
              libraryBloc.add(LibrarySortOrderChanged(sortOrder: sortOrder));
            }
          },
          dropdownMenuEntries: LibrarySortOrder.values
              .map((LibrarySortOrder sortOrder) {
                return DropdownMenuEntry<LibrarySortOrder>(
                  value: sortOrder,
                  label: sortOrder.label,
                );
              })
              .toList(growable: false),
        ),
      ],
    );
  }
}

class _QuickAccessCarousel extends StatelessWidget {
  const _QuickAccessCarousel({required this.state});

  final LibraryState state;

  @override
  Widget build(BuildContext context) {
    final LibraryBloc libraryBloc = context.read<LibraryBloc>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        LibrarySectionHeading(
          title: 'Quick Access',
          subtitle:
              'Pinned notes first, then the most recent handwriting work.',
          trailing: TextButton(
            key: const Key('quick-access-view-all-button'),
            onPressed: () {
              libraryBloc.add(
                const LibrarySurfaceChanged(
                  surface: LibrarySurface.quickAccess,
                ),
              );
            },
            child: const Text('View All'),
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 148,
          child: ListView.separated(
            key: const Key('quick-access-carousel'),
            scrollDirection: Axis.horizontal,
            itemCount: state.quickAccessNotes.length,
            separatorBuilder: (BuildContext context, int index) {
              return const SizedBox(width: 14);
            },
            itemBuilder: (BuildContext context, int index) {
              final LibraryNoteEntry note = state.quickAccessNotes[index];
              return SizedBox(
                width: 240,
                child: InkWell(
                  key: Key('quick-access-card-${note.id}'),
                  borderRadius: BorderRadius.circular(
                    LibraryVisualTokens.panelRadius,
                  ),
                  onTap: () {
                    libraryBloc.add(LibraryNoteOpened(noteId: note.id));
                  },
                  child: LibraryShellPanel(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Container(
                          key: Key('quick-access-title-band-${note.id}'),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: LibraryVisualTokens.surfaceMuted,
                            border: Border(
                              left: BorderSide(
                                color: Color(note.cover.primaryColorValue),
                                width: 4,
                              ),
                            ),
                            borderRadius: BorderRadius.circular(
                              LibraryVisualTokens.controlRadius,
                            ),
                          ),
                          child: Row(
                            children: <Widget>[
                              const Icon(Icons.sticky_note_2_outlined),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  note.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(fontWeight: FontWeight.w800),
                                ),
                              ),
                              if (note.isPinned)
                                const Icon(
                                  Icons.push_pin_outlined,
                                  color: LibraryVisualTokens.accentStrong,
                                  size: 18,
                                ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Text(
                            'Edited ${formatLibraryRelativeTime(note.updatedAt)}',
                            key: Key('quick-access-edited-time-${note.id}'),
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _QuickAccessSurface extends StatelessWidget {
  const _QuickAccessSurface({required this.state, required this.width});

  final LibraryState state;
  final double width;

  @override
  Widget build(BuildContext context) {
    return _CollectionSurface(
      key: const Key('quick-access-surface'),
      title: 'Quick Access',
      subtitle:
          'Pinned notes stay first. The rest follow the most recent activity.',
      emptyTitle: 'No quick-access notes yet',
      emptyMessage:
          'Pin notes or reopen recent work to populate this catalog without '
          'stretching the home carousel.',
      sections: state.quickAccessSections,
      width: width,
      viewMode: state.viewMode,
      onEntrySelected: (LibraryCollectionEntry entry) {
        context.read<LibraryBloc>().add(LibraryNoteOpened(noteId: entry.id));
      },
      trailingActionBuilder:
          (BuildContext context, LibraryCollectionEntry entry) {
            return _NoteEntryActions(
              noteId: entry.id,
              isFavorite: entry.isFavorite,
            );
          },
    );
  }
}

class _FavoritesSurface extends StatelessWidget {
  const _FavoritesSurface({required this.state, required this.width});

  final LibraryState state;
  final double width;

  @override
  Widget build(BuildContext context) {
    return _CollectionSurface(
      key: const Key('favorites-surface'),
      title: 'Favorites',
      subtitle:
          'Pinned notes and starred folders stay grouped but visually distinct.',
      emptyTitle: 'Favorites are empty',
      emptyMessage:
          'Star folders or pin notes from the library to build this shortcut '
          'surface.',
      sections: state.favoriteSections,
      width: width,
      viewMode: state.viewMode,
      onEntrySelected: (LibraryCollectionEntry entry) {
        if (entry.isFolder) {
          context.read<LibraryBloc>().add(
            LibraryFolderOpened(folderId: entry.id),
          );
          return;
        }
        context.read<LibraryBloc>().add(LibraryNoteOpened(noteId: entry.id));
      },
      trailingActionBuilder:
          (BuildContext context, LibraryCollectionEntry entry) {
            if (entry.isFolder) {
              return _FolderEntryActions(
                folderId: entry.id,
                isFavorite: entry.isFavorite,
              );
            }
            return _NoteEntryActions(
              noteId: entry.id,
              isFavorite: entry.isFavorite,
            );
          },
    );
  }
}

class _SearchSurface extends StatefulWidget {
  const _SearchSurface({required this.state, required this.width});

  final LibraryState state;
  final double width;

  @override
  State<_SearchSurface> createState() => _SearchSurfaceState();
}

class _SearchSurfaceState extends State<_SearchSurface> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.state.searchQuery);
  }

  @override
  void didUpdateWidget(covariant _SearchSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state.searchQuery != widget.state.searchQuery &&
        _controller.text != widget.state.searchQuery) {
      _controller.text = widget.state.searchQuery;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final LibraryBloc libraryBloc = context.read<LibraryBloc>();
    final bool hasSubmittedQuery = widget.state.searchQuery.trim().isNotEmpty;
    final bool hasResults = widget.state.searchSections.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        LibraryShellPanel(
          key: const Key('library-search-surface'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Search Library',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Search titles, previews, folder names, and template labels '
                'without leaving the library shell.',
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: LibraryVisualTokens.mutedInk,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      key: const Key('library-search-field'),
                      controller: _controller,
                      onSubmitted: (String value) {
                        libraryBloc.add(LibrarySearchSubmitted(query: value));
                      },
                      decoration: InputDecoration(
                        hintText: 'Search notes or folders',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: hasSubmittedQuery
                            ? IconButton(
                                key: const Key('library-search-clear-button'),
                                onPressed: () {
                                  _controller.clear();
                                  libraryBloc.add(const LibrarySearchCleared());
                                },
                                icon: const Icon(Icons.close),
                              )
                            : null,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  FilledButton(
                    key: const Key('library-search-submit-button'),
                    onPressed: () {
                      libraryBloc.add(
                        LibrarySearchSubmitted(query: _controller.text),
                      );
                    },
                    child: const Text('Search'),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: LibrarySearchFilter.values
                    .map((LibrarySearchFilter filter) {
                      return ChoiceChip(
                        key: Key('library-search-filter-${filter.name}'),
                        label: Text(filter.label),
                        selected: widget.state.searchFilter == filter,
                        onSelected: (bool selected) {
                          if (!selected) {
                            return;
                          }
                          libraryBloc.add(
                            LibrarySearchFilterChanged(filter: filter),
                          );
                        },
                      );
                    })
                    .toList(growable: false),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        if (!hasSubmittedQuery &&
            widget.state.searchHistory.isNotEmpty) ...<Widget>[
          LibrarySectionHeading(
            title: 'Recent searches',
            subtitle: 'Jump back into prior metadata queries quickly.',
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: widget.state.searchHistory
                .map((String query) {
                  return ActionChip(
                    key: Key('library-search-history-$query'),
                    label: Text(query),
                    onPressed: () {
                      _controller.text = query;
                      libraryBloc.add(LibrarySearchSubmitted(query: query));
                    },
                  );
                })
                .toList(growable: false),
          ),
        ] else if (!hasSubmittedQuery) ...<Widget>[
          LibraryEmptyStatePanel(
            key: const Key('library-search-idle-state'),
            title: 'Start with a library query',
            message:
                'Search metadata-driven titles, folders, or previews to open '
                'a dedicated results surface.',
            icon: Icons.search_outlined,
          ),
        ] else if (!hasResults) ...<Widget>[
          LibraryEmptyStatePanel(
            key: const Key('library-search-empty-state'),
            title: 'No results for "${widget.state.searchQuery}"',
            message:
                'Try a broader term, switch filters, or clear the query to '
                'return to the default library shell.',
            icon: Icons.manage_search_outlined,
            actionLabel: 'Clear Query',
            onActionPressed: () {
              _controller.clear();
              libraryBloc.add(const LibrarySearchCleared());
            },
          ),
        ] else ...<Widget>[
          LibraryCollectionView(
            width: widget.width,
            viewMode: widget.state.viewMode,
            sections: widget.state.searchSections,
            onEntrySelected: (LibraryCollectionEntry entry) {
              if (entry.isFolder) {
                libraryBloc.add(LibraryFolderOpened(folderId: entry.id));
                return;
              }
              libraryBloc.add(LibraryNoteOpened(noteId: entry.id));
            },
            trailingActionBuilder:
                (BuildContext context, LibraryCollectionEntry entry) {
                  if (entry.isFolder) {
                    return _FolderEntryActions(
                      folderId: entry.id,
                      isFavorite: entry.isFavorite,
                    );
                  }
                  return _NoteEntryActions(
                    noteId: entry.id,
                    isFavorite: entry.isFavorite,
                  );
                },
          ),
        ],
      ],
    );
  }
}

class _TrashSurface extends StatelessWidget {
  const _TrashSurface({required this.state, required this.width});

  final LibraryState state;
  final double width;

  @override
  Widget build(BuildContext context) {
    final LibraryBloc libraryBloc = context.read<LibraryBloc>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        LibraryShellPanel(
          key: const Key('library-trash-surface'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'Trash',
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  FilledButton.tonalIcon(
                    key: const Key('library-empty-trash-button'),
                    onPressed: state.hasTrashItems
                        ? () {
                            libraryBloc.add(
                              const LibraryTrashEmptiedRequested(),
                            );
                          }
                        : null,
                    icon: const Icon(Icons.delete_sweep_outlined),
                    label: const Text('Empty Trash'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Runtime-local recovery lasts only until the current app run '
                'ends. Closing the app clears this recovery window.',
                key: const Key('library-trash-disclosure'),
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: LibraryVisualTokens.mutedInk,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        if (!state.hasTrashItems)
          LibraryEmptyStatePanel(
            key: const Key('library-trash-empty-state'),
            title: 'Trash is empty',
            message:
                'Deleted notes and folders appear here until you restore them '
                'or the app run ends.',
            icon: Icons.delete_outline,
          )
        else
          LibraryCollectionView(
            width: width,
            viewMode: state.viewMode,
            sections: state.trashSections,
            onEntrySelected: (LibraryCollectionEntry entry) {},
            trailingActionBuilder:
                (BuildContext context, LibraryCollectionEntry entry) {
                  if (entry.isFolder) {
                    return _TrashFolderActions(folderId: entry.id);
                  }
                  return _TrashNoteActions(noteId: entry.id);
                },
          ),
      ],
    );
  }
}

class _SettingsSurface extends StatelessWidget {
  const _SettingsSurface({required this.state});

  final LibraryState state;

  @override
  Widget build(BuildContext context) {
    final LibraryBloc libraryBloc = context.read<LibraryBloc>();
    final LibraryStylusPreferences stylusPreferences =
        state.settings.stylusPreferences;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        LibraryShellPanel(
          key: const Key('library-settings-surface'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Settings',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Keep preferences scoped to the library shell, note entry, '
                'and stylus defaults.',
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: LibraryVisualTokens.mutedInk,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _SettingsGroup(
          title: 'Theme',
          subtitle: 'Apply a shell-wide visual mode for the library surfaces.',
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: LibraryThemePreference.values
                .map((LibraryThemePreference preference) {
                  return ChoiceChip(
                    key: Key('settings-theme-${preference.name}'),
                    label: Text(preference.label),
                    selected: state.settings.themePreference == preference,
                    onSelected: (bool selected) {
                      if (!selected) {
                        return;
                      }
                      libraryBloc.add(
                        LibraryThemePreferenceChanged(
                          themePreference: preference,
                        ),
                      );
                    },
                  );
                })
                .toList(growable: false),
          ),
        ),
        const SizedBox(height: 18),
        _SettingsGroup(
          title: 'Default Note Template',
          subtitle:
              'Template creation starts here, but quick blank notes stay blank.',
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: LibraryNoteTemplate.values
                .map((LibraryNoteTemplate template) {
                  return ChoiceChip(
                    key: Key('settings-template-${template.name}'),
                    label: Text(template.label),
                    selected: state.settings.defaultTemplate == template,
                    onSelected: (bool selected) {
                      if (!selected) {
                        return;
                      }
                      libraryBloc.add(
                        LibraryDefaultTemplateChanged(template: template),
                      );
                    },
                  );
                })
                .toList(growable: false),
          ),
        ),
        const SizedBox(height: 18),
        _SettingsGroup(
          title: 'Stylus Defaults',
          subtitle: 'New notes inherit these default brush and eraser values.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children:
                    <MapEntry<String, int>>[
                          const MapEntry<String, int>('Forest', 0xFF1F5C4F),
                          const MapEntry<String, int>('Blue', 0xFF335CC9),
                          const MapEntry<String, int>('Coral', 0xFFBE6247),
                        ]
                        .map((MapEntry<String, int> colorOption) {
                          return ChoiceChip(
                            key: Key(
                              'settings-stylus-color-${colorOption.key}',
                            ),
                            label: Text(colorOption.key),
                            selected:
                                stylusPreferences.defaultBrushColorValue ==
                                colorOption.value,
                            onSelected: (bool selected) {
                              if (!selected) {
                                return;
                              }
                              libraryBloc.add(
                                LibraryStylusColorChanged(
                                  colorValue: colorOption.value,
                                ),
                              );
                            },
                          );
                        })
                        .toList(growable: false),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: <double>[2.5, 3.25, 4.5]
                    .map((double size) {
                      return ChoiceChip(
                        key: Key('settings-stylus-size-$size'),
                        label: Text('${size.toStringAsFixed(2)} px'),
                        selected: stylusPreferences.defaultBrushSize == size,
                        onSelected: (bool selected) {
                          if (!selected) {
                            return;
                          }
                          libraryBloc.add(LibraryStylusSizeChanged(size: size));
                        },
                      );
                    })
                    .toList(growable: false),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: InkEraserMode.values
                    .map((InkEraserMode eraserMode) {
                      return ChoiceChip(
                        key: Key('settings-eraser-${eraserMode.name}'),
                        label: Text(eraserMode.label),
                        selected:
                            stylusPreferences.defaultEraserMode == eraserMode,
                        onSelected: (bool selected) {
                          if (!selected) {
                            return;
                          }
                          libraryBloc.add(
                            LibraryStylusEraserModeChanged(
                              eraserMode: eraserMode,
                            ),
                          );
                        },
                      );
                    })
                    .toList(growable: false),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CollectionSurface extends StatelessWidget {
  const _CollectionSurface({
    required this.title,
    required this.subtitle,
    required this.emptyTitle,
    required this.emptyMessage,
    required this.sections,
    required this.width,
    required this.viewMode,
    required this.onEntrySelected,
    this.trailingActionBuilder,
    super.key,
  });

  final String title;
  final String subtitle;
  final String emptyTitle;
  final String emptyMessage;
  final List<LibraryCollectionSection> sections;
  final double width;
  final LibraryViewMode viewMode;
  final ValueChanged<LibraryCollectionEntry> onEntrySelected;
  final Widget? Function(BuildContext context, LibraryCollectionEntry entry)?
  trailingActionBuilder;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        LibraryShellPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                subtitle,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: LibraryVisualTokens.mutedInk,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        if (sections.isEmpty)
          LibraryEmptyStatePanel(
            title: emptyTitle,
            message: emptyMessage,
            icon: Icons.layers_clear_outlined,
          )
        else
          LibraryCollectionView(
            width: width,
            viewMode: viewMode,
            sections: sections,
            onEntrySelected: onEntrySelected,
            trailingActionBuilder: trailingActionBuilder,
          ),
      ],
    );
  }
}

class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LibraryShellPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: LibraryVisualTokens.mutedInk,
            ),
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class _ViewModeButton extends StatelessWidget {
  const _ViewModeButton({
    required super.key,
    required this.label,
    required this.icon,
    required this.isActive,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final bool isActive;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    if (isActive) {
      return FilledButton.icon(
        onPressed: onPressed,
        icon: Icon(icon),
        label: Text(label),
      );
    }
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon),
      label: Text(label),
    );
  }
}

class _FolderEntryActions extends StatelessWidget {
  const _FolderEntryActions({required this.folderId, required this.isFavorite});

  final String folderId;
  final bool isFavorite;

  @override
  Widget build(BuildContext context) {
    final LibraryBloc libraryBloc = context.read<LibraryBloc>();

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        IconButton(
          key: Key('library-toggle-folder-favorite-$folderId'),
          tooltip: isFavorite ? 'Remove from Favorites' : 'Add to Favorites',
          color: isFavorite
              ? LibraryVisualTokens.accentStrong
              : LibraryVisualTokens.ink,
          onPressed: () {
            libraryBloc.add(LibraryFolderFavoriteToggled(folderId: folderId));
          },
          icon: Icon(
            isFavorite ? Icons.star_rounded : Icons.star_outline_rounded,
          ),
        ),
        IconButton(
          key: Key('library-trash-folder-$folderId'),
          tooltip: 'Move folder to Trash',
          color: LibraryVisualTokens.destructive,
          onPressed: () {
            libraryBloc.add(
              LibraryFolderMovedToTrashRequested(folderId: folderId),
            );
          },
          icon: const Icon(Icons.delete_outline),
        ),
      ],
    );
  }
}

class _NoteEntryActions extends StatelessWidget {
  const _NoteEntryActions({required this.noteId, required this.isFavorite});

  final String noteId;
  final bool isFavorite;

  @override
  Widget build(BuildContext context) {
    final LibraryBloc libraryBloc = context.read<LibraryBloc>();

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        IconButton(
          key: Key('library-toggle-note-favorite-$noteId'),
          tooltip: isFavorite ? 'Remove from Favorites' : 'Add to Favorites',
          color: isFavorite
              ? LibraryVisualTokens.accentStrong
              : LibraryVisualTokens.ink,
          onPressed: () {
            libraryBloc.add(LibraryNoteFavoriteToggled(noteId: noteId));
          },
          icon: Icon(isFavorite ? Icons.push_pin : Icons.push_pin_outlined),
        ),
        IconButton(
          key: Key('library-trash-note-$noteId'),
          tooltip: 'Move note to Trash',
          color: LibraryVisualTokens.destructive,
          onPressed: () {
            libraryBloc.add(LibraryNoteMovedToTrashRequested(noteId: noteId));
          },
          icon: const Icon(Icons.delete_outline),
        ),
      ],
    );
  }
}

class _TrashFolderActions extends StatelessWidget {
  const _TrashFolderActions({required this.folderId});

  final String folderId;

  @override
  Widget build(BuildContext context) {
    final LibraryBloc libraryBloc = context.read<LibraryBloc>();

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        IconButton(
          key: Key('library-restore-folder-$folderId'),
          tooltip: 'Restore folder',
          color: LibraryVisualTokens.accentStrong,
          onPressed: () {
            libraryBloc.add(LibraryFolderRestoreRequested(folderId: folderId));
          },
          icon: const Icon(Icons.restore_outlined),
        ),
        IconButton(
          key: Key('library-delete-folder-$folderId'),
          tooltip: 'Delete permanently',
          color: LibraryVisualTokens.destructive,
          onPressed: () {
            libraryBloc.add(
              LibraryFolderPermanentDeleteRequested(folderId: folderId),
            );
          },
          icon: const Icon(Icons.delete_forever_outlined),
        ),
      ],
    );
  }
}

class _TrashNoteActions extends StatelessWidget {
  const _TrashNoteActions({required this.noteId});

  final String noteId;

  @override
  Widget build(BuildContext context) {
    final LibraryBloc libraryBloc = context.read<LibraryBloc>();

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        IconButton(
          key: Key('library-restore-note-$noteId'),
          tooltip: 'Restore note',
          color: LibraryVisualTokens.accentStrong,
          onPressed: () {
            libraryBloc.add(LibraryNoteRestoreRequested(noteId: noteId));
          },
          icon: const Icon(Icons.restore_outlined),
        ),
        IconButton(
          key: Key('library-delete-note-$noteId'),
          tooltip: 'Delete permanently',
          color: LibraryVisualTokens.destructive,
          onPressed: () {
            libraryBloc.add(
              LibraryNotePermanentDeleteRequested(noteId: noteId),
            );
          },
          icon: const Icon(Icons.delete_forever_outlined),
        ),
      ],
    );
  }
}
