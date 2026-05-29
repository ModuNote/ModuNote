import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:modu_note/workbench/library/library_bloc.dart';
import 'package:modu_note/workbench/library/library_event.dart';
import 'package:modu_note/workbench/library/library_models.dart';
import 'package:modu_note/workbench/library/library_state.dart';
import 'package:modu_note/workbench/library/widgets/library_shell_panel.dart';
import 'package:modu_note/workbench/library/widgets/library_visual_tokens.dart';

/// Sidebar used by the library-first home shell.
class NoteLibrarySidebar extends StatelessWidget {
  /// Creates the note-library sidebar.
  const NoteLibrarySidebar({required this.state, super.key});

  /// Current library shell state.
  final LibraryState state;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final LibraryBloc libraryBloc = context.read<LibraryBloc>();

    return LibraryShellPanel(
      key: const Key('library-sidebar'),
      padding: const EdgeInsets.fromLTRB(14, 18, 14, 12),
      backgroundColor: LibraryVisualTokens.workbenchPanel,
      borderColor: LibraryVisualTokens.workbenchBorder,
      boxShadow: LibraryVisualTokens.chromeShadow,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const _BrandMark(),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'ModuNote',
                  key: const Key('library-brand'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleLarge?.copyWith(
                    color: LibraryVisualTokens.ink,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Notes, folders, and recent work',
            style: textTheme.bodyMedium?.copyWith(
              color: LibraryVisualTokens.mutedInk,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            key: const Key('library-sidebar-search-button'),
            onPressed: () {
              libraryBloc.add(
                const LibrarySurfaceChanged(surface: LibrarySurface.search),
              );
            },
            icon: const Icon(Icons.search),
            label: const Text('Search Library'),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: <Widget>[
                _SidebarSection(
                  title: 'Navigation',
                  child: Column(
                    children: <Widget>[
                      _SidebarActionButton(
                        key: const Key('library-home-button'),
                        label: 'Home Library',
                        icon: Icons.home_outlined,
                        isActive: state.activeSurface == LibrarySurface.home,
                        onPressed: () {
                          libraryBloc.add(const LibraryRootRequested());
                        },
                      ),
                      _SidebarActionButton(
                        key: const Key('library-quick-access-button'),
                        label: 'Quick Access',
                        icon: Icons.bolt_outlined,
                        isActive:
                            state.activeSurface == LibrarySurface.quickAccess,
                        onPressed: () {
                          libraryBloc.add(
                            const LibrarySurfaceChanged(
                              surface: LibrarySurface.quickAccess,
                            ),
                          );
                        },
                      ),
                      _SidebarActionButton(
                        key: const Key('library-favorites-button'),
                        label: 'Favorites',
                        icon: Icons.star_border_rounded,
                        isActive:
                            state.activeSurface == LibrarySurface.favorites,
                        onPressed: () {
                          libraryBloc.add(
                            const LibrarySurfaceChanged(
                              surface: LibrarySurface.favorites,
                            ),
                          );
                        },
                      ),
                      _SidebarActionButton(
                        key: const Key('library-trash-button'),
                        label: 'Trash',
                        icon: Icons.delete_outline,
                        isActive: state.activeSurface == LibrarySurface.trash,
                        onPressed: () {
                          libraryBloc.add(
                            const LibrarySurfaceChanged(
                              surface: LibrarySurface.trash,
                            ),
                          );
                        },
                      ),
                      _SidebarActionButton(
                        key: const Key('library-settings-button'),
                        label: 'Settings',
                        icon: Icons.tune_outlined,
                        isActive:
                            state.activeSurface == LibrarySurface.settings,
                        onPressed: () {
                          libraryBloc.add(
                            const LibrarySurfaceChanged(
                              surface: LibrarySurface.settings,
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                if (state.favoriteNotes.isNotEmpty)
                  _SidebarSection(
                    title: 'Pinned Notes',
                    child: Column(
                      children: state.favoriteNotes
                          .map((LibraryNoteEntry note) {
                            return _NoteShortcutTile(
                              key: Key('library-pinned-note-${note.id}'),
                              note: note,
                              icon: Icons.push_pin_outlined,
                              onTap: () {
                                libraryBloc.add(
                                  LibraryNoteOpened(noteId: note.id),
                                );
                              },
                            );
                          })
                          .toList(growable: false),
                    ),
                  ),
                _SidebarSection(
                  title: 'Recent Notes',
                  child: Column(
                    children: state.recentNotes
                        .map((LibraryNoteEntry note) {
                          return _NoteShortcutTile(
                            key: Key('library-recent-note-${note.id}'),
                            note: note,
                            icon: Icons.history,
                            onTap: () {
                              libraryBloc.add(
                                LibraryNoteOpened(noteId: note.id),
                              );
                            },
                          );
                        })
                        .toList(growable: false),
                  ),
                ),
                _SidebarSection(
                  title: 'Folders',
                  child: Column(
                    children: state.rootFolders
                        .map((LibraryFolderEntry folder) {
                          return _FolderTreeTile(
                            folder: folder,
                            state: state,
                            depth: 0,
                          );
                        })
                        .toList(growable: false),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SidebarSection extends StatelessWidget {
  const _SidebarSection({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(left: 6, bottom: 10),
            child: Text(
              title,
              style: textTheme.labelLarge?.copyWith(
                color: LibraryVisualTokens.subtleInk,
                letterSpacing: 0.3,
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _SidebarActionButton extends StatelessWidget {
  const _SidebarActionButton({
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
    return ListTile(
      minVerticalPadding: 8,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10),
      selected: isActive,
      selectedTileColor: LibraryVisualTokens.activeFill,
      tileColor: isActive ? LibraryVisualTokens.activeFill : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(LibraryVisualTokens.sidebarRadius),
        side: BorderSide(
          color: isActive
              ? LibraryVisualTokens.workbenchBorder
              : Colors.transparent,
        ),
      ),
      onTap: onPressed,
      leading: Icon(
        icon,
        color: isActive
            ? LibraryVisualTokens.ink
            : LibraryVisualTokens.mutedInk,
      ),
      title: Text(
        label,
        style: TextStyle(
          color: isActive
              ? LibraryVisualTokens.ink
              : LibraryVisualTokens.mutedInk,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _NoteShortcutTile extends StatelessWidget {
  const _NoteShortcutTile({
    required super.key,
    required this.note,
    required this.icon,
    required this.onTap,
  });

  final LibraryNoteEntry note;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 6),
      dense: true,
      onTap: onTap,
      leading: Icon(icon, color: LibraryVisualTokens.subtleInk, size: 18),
      title: Text(
        note.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: textTheme.bodyLarge?.copyWith(
          color: LibraryVisualTokens.ink,
          fontWeight: FontWeight.w700,
        ),
      ),
      subtitle: Text(
        formatLibraryRelativeTime(note.recentActivityAt),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: textTheme.bodySmall?.copyWith(
          color: LibraryVisualTokens.subtleInk,
        ),
      ),
    );
  }
}

class _FolderTreeTile extends StatelessWidget {
  const _FolderTreeTile({
    required this.folder,
    required this.state,
    required this.depth,
  });

  final LibraryFolderEntry folder;
  final LibraryState state;
  final int depth;

  @override
  Widget build(BuildContext context) {
    final LibraryBloc libraryBloc = context.read<LibraryBloc>();
    final bool isActive =
        state.activeSurface == LibrarySurface.home &&
        state.currentFolderId == folder.id;
    final List<LibraryFolderEntry> children = state.childFoldersFor(folder.id);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        ListTile(
          key: Key('library-tree-folder-${folder.id}'),
          contentPadding: EdgeInsets.only(left: 8 + (depth * 18), right: 8),
          dense: true,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(
              LibraryVisualTokens.sidebarRadius,
            ),
          ),
          tileColor: isActive ? LibraryVisualTokens.activeFill : null,
          onTap: () {
            libraryBloc.add(LibraryFolderOpened(folderId: folder.id));
          },
          leading: Icon(
            Icons.folder_outlined,
            color: Color(folder.accentColorValue),
            size: 18,
          ),
          title: Text(
            folder.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: isActive
                  ? LibraryVisualTokens.ink
                  : LibraryVisualTokens.mutedInk,
              fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
          trailing: folder.isFavorite
              ? const Icon(
                  Icons.star_rounded,
                  color: LibraryVisualTokens.accent,
                  size: 18,
                )
              : null,
        ),
        ...children.map((LibraryFolderEntry child) {
          return _FolderTreeTile(folder: child, state: state, depth: depth + 1);
        }),
      ],
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: LibraryVisualTokens.accent,
        borderRadius: BorderRadius.circular(LibraryVisualTokens.controlRadius),
      ),
      child: const SizedBox(
        width: 30,
        height: 30,
        child: Icon(
          Icons.edit_note_rounded,
          color: LibraryVisualTokens.onAccent,
          size: 19,
        ),
      ),
    );
  }
}
