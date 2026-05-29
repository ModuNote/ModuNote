import 'package:flutter/material.dart';
import 'package:modu_note/workbench/library/library_models.dart';
import 'package:modu_note/workbench/library/widgets/library_visual_tokens.dart';

/// Floating create affordance used by the library shell.
class NoteCreationFab extends StatelessWidget {
  /// Creates the library create affordance.
  const NoteCreationFab({
    required this.defaultTemplate,
    required this.onCreateFolderRequested,
    required this.onCreateBlankNoteRequested,
    required this.onCreateTemplateNoteRequested,
    super.key,
  });

  /// Default template preselected by richer creation flows.
  final LibraryNoteTemplate defaultTemplate;

  /// Callback triggered when the user confirms a new folder title.
  final ValueChanged<String> onCreateFolderRequested;

  /// Callback triggered when the user requests a new blank note.
  final VoidCallback onCreateBlankNoteRequested;

  /// Callback triggered when the user confirms a templated note.
  final void Function(LibraryNoteTemplate template, LibraryNoteCover? cover)
  onCreateTemplateNoteRequested;

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton.extended(
      key: const Key('library-create-fab'),
      tooltip: 'Create library item',
      onPressed: () => _handlePressed(context),
      icon: const Icon(Icons.add),
      label: const Text('Create'),
    );
  }

  /// Resolves the first create action selected from the bottom sheet.
  Future<void> _handlePressed(BuildContext context) async {
    final _CreateAction? action = await showModalBottomSheet<_CreateAction>(
      context: context,
      builder: (BuildContext context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                ListTile(
                  key: const Key('create-folder-action'),
                  leading: const Icon(Icons.create_new_folder_outlined),
                  title: const Text('New Folder'),
                  subtitle: const Text(
                    'Add a folder to the current container.',
                  ),
                  onTap: () {
                    Navigator.of(context).pop(_CreateAction.folder);
                  },
                ),
                ListTile(
                  key: const Key('create-note-action'),
                  leading: const Icon(Icons.note_add_outlined),
                  title: const Text('Quick Blank Note'),
                  subtitle: const Text('Open a plain note immediately.'),
                  onTap: () {
                    Navigator.of(context).pop(_CreateAction.quickBlankNote);
                  },
                ),
                ListTile(
                  key: const Key('create-template-note-action'),
                  leading: const Icon(Icons.layers_outlined),
                  title: const Text('Note With Template'),
                  subtitle: const Text(
                    'Choose a first-page template and optional cover.',
                  ),
                  onTap: () {
                    Navigator.of(context).pop(_CreateAction.templatedNote);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );

    if (!context.mounted || action == null) {
      return;
    }
    if (action == _CreateAction.quickBlankNote) {
      onCreateBlankNoteRequested();
      return;
    }
    if (action == _CreateAction.folder) {
      final String? folderTitle = await _showFolderDialog(context);
      if (folderTitle == null || folderTitle.trim().isEmpty) {
        return;
      }
      onCreateFolderRequested(folderTitle.trim());
      return;
    }

    final _TemplateNoteSelection? selection =
        await showModalBottomSheet<_TemplateNoteSelection>(
          context: context,
          isScrollControlled: true,
          builder: (BuildContext context) {
            return _TemplateNoteSheet(defaultTemplate: defaultTemplate);
          },
        );
    if (!context.mounted || selection == null) {
      return;
    }
    onCreateTemplateNoteRequested(selection.template, selection.cover);
  }

  /// Prompts the user for a new folder name.
  Future<String?> _showFolderDialog(BuildContext context) async {
    final TextEditingController controller = TextEditingController();

    return showDialog<String>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Create Folder'),
          content: TextField(
            key: const Key('create-folder-name-field'),
            controller: controller,
            autofocus: true,
            textInputAction: TextInputAction.done,
            onSubmitted: (String value) {
              Navigator.of(context).pop(value);
            },
            decoration: const InputDecoration(
              labelText: 'Folder name',
              hintText: 'Lecture Notes',
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
              },
              child: const Text('Cancel'),
            ),
            FilledButton(
              key: const Key('create-folder-confirm-button'),
              onPressed: () {
                Navigator.of(context).pop(controller.text);
              },
              child: const Text('Create'),
            ),
          ],
        );
      },
    );
  }
}

class _TemplateNoteSheet extends StatefulWidget {
  const _TemplateNoteSheet({required this.defaultTemplate});

  final LibraryNoteTemplate defaultTemplate;

  @override
  State<_TemplateNoteSheet> createState() => _TemplateNoteSheetState();
}

class _TemplateNoteSheetState extends State<_TemplateNoteSheet> {
  late LibraryNoteTemplate _selectedTemplate;
  LibraryNoteCover? _selectedCover;

  @override
  void initState() {
    super.initState();
    _selectedTemplate = widget.defaultTemplate;
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: 20 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Create Note',
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              'Choose a built-in template and optionally assign a cover '
              'before the editor opens.',
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: LibraryVisualTokens.mutedInk,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Template',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: LibraryNoteTemplate.values
                  .map((LibraryNoteTemplate template) {
                    return ChoiceChip(
                      key: Key('template-option-${template.name}'),
                      label: Text(template.label),
                      selected: _selectedTemplate == template,
                      onSelected: (bool selected) {
                        if (!selected) {
                          return;
                        }
                        setState(() {
                          _selectedTemplate = template;
                        });
                      },
                    );
                  })
                  .toList(growable: false),
            ),
            const SizedBox(height: 18),
            Text(
              'Cover',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              'Skip cover choice to use the default sand cover.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: LibraryVisualTokens.mutedInk,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: <Widget>[
                ChoiceChip(
                  key: const Key('cover-option-default'),
                  label: const Text('Default'),
                  selected: _selectedCover == null,
                  onSelected: (bool selected) {
                    if (!selected) {
                      return;
                    }
                    setState(() {
                      _selectedCover = null;
                    });
                  },
                ),
                ...LibraryNoteCover.values.map((LibraryNoteCover cover) {
                  return ChoiceChip(
                    key: Key('cover-option-${cover.name}'),
                    label: Text(cover.label),
                    selected: _selectedCover == cover,
                    onSelected: (bool selected) {
                      if (!selected) {
                        return;
                      }
                      setState(() {
                        _selectedCover = cover;
                      });
                    },
                  );
                }),
              ],
            ),
            const SizedBox(height: 22),
            Row(
              children: <Widget>[
                TextButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
                  child: const Text('Cancel'),
                ),
                const Spacer(),
                FilledButton(
                  key: const Key('create-template-confirm-button'),
                  onPressed: () {
                    Navigator.of(context).pop(
                      _TemplateNoteSelection(
                        template: _selectedTemplate,
                        cover: _selectedCover,
                      ),
                    );
                  },
                  child: const Text('Open Note'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TemplateNoteSelection {
  const _TemplateNoteSelection({required this.template, required this.cover});

  final LibraryNoteTemplate template;
  final LibraryNoteCover? cover;
}

enum _CreateAction { folder, quickBlankNote, templatedNote }
