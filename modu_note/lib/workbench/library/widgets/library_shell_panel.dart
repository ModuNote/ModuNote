import 'package:flutter/material.dart';
import 'package:modu_note/workbench/library/widgets/library_visual_tokens.dart';

/// Shared document-surface panel used by the library shell.
class LibraryShellPanel extends StatelessWidget {
  /// Creates a shared library shell panel.
  const LibraryShellPanel({
    required this.child,
    super.key,
    this.padding = const EdgeInsets.all(20),
    this.borderRadius = const BorderRadius.all(
      Radius.circular(LibraryVisualTokens.panelRadius),
    ),
    this.backgroundColor = LibraryVisualTokens.surfaceElevated,
    this.borderColor = LibraryVisualTokens.border,
    this.boxShadow = LibraryVisualTokens.panelShadow,
  });

  /// Child rendered inside the panel.
  final Widget child;

  /// Internal content padding.
  final EdgeInsetsGeometry padding;

  /// Rounded outline applied to the panel.
  final BorderRadius borderRadius;

  /// Background color applied to the panel surface.
  final Color backgroundColor;

  /// Hairline border color applied to the panel.
  final Color borderColor;

  /// Optional elevation shadow applied to the panel.
  final List<BoxShadow> boxShadow;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: borderRadius,
        border: Border.all(
          color: borderColor,
          width: LibraryVisualTokens.hairline,
        ),
        boxShadow: boxShadow,
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

/// Formats a recent timestamp for library cards and quick-access lists.
String formatLibraryRelativeTime(DateTime timestamp) {
  final Duration difference = DateTime.now().difference(timestamp);
  if (difference.inMinutes < 1) {
    return 'Just now';
  }
  if (difference.inHours < 1) {
    return '${difference.inMinutes}m ago';
  }
  if (difference.inDays < 1) {
    return '${difference.inHours}h ago';
  }
  if (difference.inDays == 1) {
    return 'Yesterday';
  }
  return '${timestamp.month}/${timestamp.day}';
}
