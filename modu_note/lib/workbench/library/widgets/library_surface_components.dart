import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:modu_note/workbench/library/library_models.dart';
import 'package:modu_note/workbench/library/widgets/library_shell_panel.dart';
import 'package:modu_note/workbench/library/widgets/library_visual_tokens.dart';

/// Shared section heading used across Phase 2 library surfaces.
class LibrarySectionHeading extends StatelessWidget {
  /// Creates a shared library section heading.
  const LibrarySectionHeading({
    required this.title,
    required this.subtitle,
    this.trailing,
    super.key,
  });

  /// User-visible heading title.
  final String title;

  /// Supporting subtitle shown below the title.
  final String subtitle;

  /// Optional trailing action shown on the same row as the title.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: textTheme.bodyMedium?.copyWith(
                  color: LibraryVisualTokens.mutedInk,
                ),
              ),
            ],
          ),
        ),
        if (trailing case final Widget trailing) trailing,
      ],
    );
  }
}

/// Reusable empty-state panel used by Favorites, Search, Trash, and Home.
class LibraryEmptyStatePanel extends StatelessWidget {
  /// Creates a shared library empty-state panel.
  const LibraryEmptyStatePanel({
    required this.title,
    required this.message,
    required this.icon,
    this.actionLabel,
    this.onActionPressed,
    super.key,
  });

  /// User-visible empty-state title.
  final String title;

  /// Supporting empty-state copy.
  final String message;

  /// Leading icon displayed above the copy.
  final IconData icon;

  /// Optional action button label.
  final String? actionLabel;

  /// Optional action callback.
  final VoidCallback? onActionPressed;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return LibraryShellPanel(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Column(
          children: <Widget>[
            Icon(icon, size: 42),
            const SizedBox(height: 16),
            Text(
              title,
              style: textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: textTheme.bodyLarge?.copyWith(
                color: LibraryVisualTokens.mutedInk,
                height: 1.5,
              ),
            ),
            if (actionLabel != null && onActionPressed != null) ...<Widget>[
              const SizedBox(height: 16),
              FilledButton(
                onPressed: onActionPressed,
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Shared mixed-item collection renderer for Favorites, Search, and Trash.
class LibraryCollectionView extends StatelessWidget {
  /// Creates a shared mixed-item collection renderer.
  const LibraryCollectionView({
    required this.width,
    required this.viewMode,
    required this.sections,
    required this.onEntrySelected,
    this.trailingActionBuilder,
    super.key,
  });

  /// Available width used to compute grid columns.
  final double width;

  /// Active layout mode for the rendered collection.
  final LibraryViewMode viewMode;

  /// Grouped sections to render.
  final List<LibraryCollectionSection> sections;

  /// Callback triggered when the user selects one collection entry.
  final ValueChanged<LibraryCollectionEntry> onEntrySelected;

  /// Optional per-entry trailing action builder.
  final Widget? Function(BuildContext context, LibraryCollectionEntry entry)?
  trailingActionBuilder;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: sections
          .expand((LibraryCollectionSection section) {
            return <Widget>[
              LibrarySectionHeading(
                key: Key('library-section-${section.id}'),
                title: section.title,
                subtitle: _subtitleForSection(section),
              ),
              const SizedBox(height: 14),
              _LibraryCollectionGrid(
                width: width,
                viewMode: viewMode,
                items: section.items,
                itemBuilder: (LibraryCollectionEntry entry) {
                  return _LibraryCollectionEntryCard(
                    entry: entry,
                    viewMode: viewMode,
                    onTap: () => onEntrySelected(entry),
                    trailingAction: trailingActionBuilder?.call(context, entry),
                  );
                },
              ),
              const SizedBox(height: 22),
            ];
          })
          .toList(growable: false),
    );
  }

  /// Builds section subtitle copy based on the rendered item count.
  String _subtitleForSection(LibraryCollectionSection section) {
    final int itemCount = section.items.length;
    if (itemCount == 1) {
      return '1 item';
    }
    return '$itemCount items';
  }
}

class _LibraryCollectionGrid extends StatelessWidget {
  const _LibraryCollectionGrid({
    required this.width,
    required this.viewMode,
    required this.items,
    required this.itemBuilder,
  });

  final double width;
  final LibraryViewMode viewMode;
  final List<LibraryCollectionEntry> items;
  final Widget Function(LibraryCollectionEntry item) itemBuilder;

  @override
  Widget build(BuildContext context) {
    if (viewMode == LibraryViewMode.list) {
      return Column(
        children: items
            .map((LibraryCollectionEntry item) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: itemBuilder(item),
              );
            })
            .toList(growable: false),
      );
    }

    final int columnCount = math.max(1, (width / 270).floor());
    final double cardWidth =
        (width - (math.max(0, columnCount - 1) * 14)) / columnCount;

    return Wrap(
      spacing: 14,
      runSpacing: 14,
      children: items
          .map((LibraryCollectionEntry item) {
            return SizedBox(width: cardWidth, child: itemBuilder(item));
          })
          .toList(growable: false),
    );
  }
}

class _LibraryCollectionEntryCard extends StatelessWidget {
  const _LibraryCollectionEntryCard({
    required this.entry,
    required this.viewMode,
    required this.onTap,
    this.trailingAction,
  });

  final LibraryCollectionEntry entry;
  final LibraryViewMode viewMode;
  final VoidCallback onTap;
  final Widget? trailingAction;

  @override
  Widget build(BuildContext context) {
    if (viewMode == LibraryViewMode.list) {
      return _LibraryCollectionListTile(
        entry: entry,
        onTap: onTap,
        trailingAction: trailingAction,
      );
    }

    final TextTheme textTheme = Theme.of(context).textTheme;

    return InkWell(
      key: Key('library-entry-card-${entry.kind.name}-${entry.id}'),
      borderRadius: BorderRadius.circular(LibraryVisualTokens.panelRadius),
      onTap: onTap,
      child: LibraryShellPanel(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                _EntryPreviewBadge(entry: entry),
                const Spacer(),
                if (trailingAction case final Widget trailingAction)
                  trailingAction,
              ],
            ),
            const SizedBox(height: 16),
            Text(
              entry.title,
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (entry.isFolder) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                _folderDescription(entry),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodyMedium?.copyWith(
                  color: LibraryVisualTokens.mutedInk,
                  height: 1.4,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                _InfoChip(label: entry.isNote ? 'Note' : 'Folder'),
                if (entry.template != null)
                  _InfoChip(label: entry.template!.label),
                if (entry.parentFolderTitle != null)
                  _InfoChip(label: entry.parentFolderTitle!),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Updated ${formatLibraryRelativeTime(entry.updatedAt)}',
              style: textTheme.labelLarge?.copyWith(
                color: LibraryVisualTokens.subtleInk,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Builds the short folder-only description copy for one card.
  String _folderDescription(LibraryCollectionEntry entry) {
    final int itemCount = entry.itemCount ?? 0;
    if (itemCount == 1) {
      return '1 item';
    }
    return '$itemCount items';
  }
}

class _LibraryCollectionListTile extends StatelessWidget {
  const _LibraryCollectionListTile({
    required this.entry,
    required this.onTap,
    this.trailingAction,
  });

  final LibraryCollectionEntry entry;
  final VoidCallback onTap;
  final Widget? trailingAction;

  @override
  Widget build(BuildContext context) {
    return LibraryShellPanel(
      child: ListTile(
        key: Key('library-entry-card-${entry.kind.name}-${entry.id}'),
        contentPadding: EdgeInsets.zero,
        onTap: onTap,
        leading: _EntryPreviewBadge(entry: entry, compact: true),
        title: Text(
          entry.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        subtitle: Text(
          entry.isFolder
              ? '${entry.itemCount ?? 0} items'
              : 'Updated ${formatLibraryRelativeTime(entry.updatedAt)}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: trailingAction,
      ),
    );
  }
}

class _EntryPreviewBadge extends StatelessWidget {
  const _EntryPreviewBadge({required this.entry, this.compact = false});

  final LibraryCollectionEntry entry;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (entry.isFolder) {
      if (compact) {
        return Icon(
          Icons.folder_copy_outlined,
          color: Color(
            entry.accentColorValue ?? LibraryVisualTokens.accentValue,
          ),
        );
      }
      return DecoratedBox(
        decoration: BoxDecoration(
          color: Color(
            entry.accentColorValue ?? LibraryVisualTokens.accentValue,
          ).withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(
            LibraryVisualTokens.controlRadius,
          ),
          border: Border.all(color: LibraryVisualTokens.border),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Icon(
            Icons.folder_copy_outlined,
            color: Color(
              entry.accentColorValue ?? LibraryVisualTokens.accentValue,
            ),
          ),
        ),
      );
    }

    final LibraryNoteCover cover = entry.cover ?? LibraryNoteCover.sand;
    if (compact) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: LibraryVisualTokens.surfaceMuted,
          border: Border(
            left: BorderSide(color: Color(cover.primaryColorValue), width: 3),
          ),
          borderRadius: BorderRadius.circular(
            LibraryVisualTokens.controlRadius,
          ),
        ),
        child: const SizedBox.square(
          dimension: 40,
          child: Icon(Icons.sticky_note_2_outlined, size: 20),
        ),
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        color: LibraryVisualTokens.surfaceMuted,
        border: Border(
          left: BorderSide(color: Color(cover.primaryColorValue), width: 4),
        ),
        borderRadius: BorderRadius.circular(LibraryVisualTokens.controlRadius),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Icon(Icons.sticky_note_2_outlined),
            const SizedBox(height: 6),
            Text(
              cover.label,
              style: Theme.of(
                context,
              ).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: LibraryVisualTokens.surfaceMuted,
        borderRadius: BorderRadius.circular(LibraryVisualTokens.controlRadius),
        border: Border.all(color: LibraryVisualTokens.border),
      ),
      child: Text(label),
    );
  }
}
