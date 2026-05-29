import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

/// Supported screenshot source surfaces for extension capture requests.
enum EditorRegionScreenshotSource {
  /// The currently visible editor canvas surface.
  editor,
}

/// Serialization helpers for [EditorRegionScreenshotSource].
extension EditorRegionScreenshotSourceSerialization
    on EditorRegionScreenshotSource {
  /// Stable bridge value for the screenshot source.
  String get bridgeValue {
    switch (this) {
      case EditorRegionScreenshotSource.editor:
        return 'editor';
    }
  }
}

/// Supported screenshot output formats for extension capture requests.
enum EditorRegionScreenshotFormat {
  /// PNG image output.
  png,
}

/// Serialization helpers for [EditorRegionScreenshotFormat].
extension EditorRegionScreenshotFormatSerialization
    on EditorRegionScreenshotFormat {
  /// Stable bridge value for the screenshot format.
  String get bridgeValue {
    switch (this) {
      case EditorRegionScreenshotFormat.png:
        return 'image/png';
    }
  }
}

/// Request data for one editor region screenshot capture.
class EditorRegionScreenshotRequest {
  /// Creates a screenshot capture request.
  const EditorRegionScreenshotRequest({
    this.source = EditorRegionScreenshotSource.editor,
    this.format = EditorRegionScreenshotFormat.png,
  });

  /// Parses a bridge payload into a screenshot request.
  factory EditorRegionScreenshotRequest.fromJson(Map<String, Object?> json) {
    return EditorRegionScreenshotRequest(
      source: _sourceFromJson(json['source']),
      format: _formatFromJson(json['format']),
    );
  }

  /// Source surface to capture from.
  final EditorRegionScreenshotSource source;

  /// Requested image format.
  final EditorRegionScreenshotFormat format;
}

/// Successful editor region screenshot capture result.
class EditorRegionScreenshot {
  /// Creates a screenshot capture result.
  const EditorRegionScreenshot({
    required this.captureId,
    required this.mimeType,
    required this.width,
    required this.height,
    required this.bytes,
    required this.source,
    required this.createdAt,
    this.documentId,
    this.pageId,
  });

  /// Stable capture identifier scoped to the current app session.
  final String captureId;

  /// MIME type of the encoded image.
  final String mimeType;

  /// Encoded image width in physical pixels.
  final int width;

  /// Encoded image height in physical pixels.
  final int height;

  /// Encoded image bytes.
  final Uint8List bytes;

  /// Source surface that produced the capture.
  final EditorRegionScreenshotSource source;

  /// Optional active document identifier.
  final String? documentId;

  /// Optional active page identifier.
  final String? pageId;

  /// Capture creation timestamp.
  final DateTime createdAt;

  /// Data URL representation for HTML extension widgets.
  String get dataUrl {
    return 'data:$mimeType;base64,${base64Encode(bytes)}';
  }

  /// Converts this result into a serializable bridge payload.
  Map<String, Object?> toJson() {
    return <String, Object?>{
      'captureId': captureId,
      'mimeType': mimeType,
      'width': width,
      'height': height,
      'dataUrl': dataUrl,
      'source': source.bridgeValue,
      'documentId': documentId,
      'pageId': pageId,
      'createdAt': createdAt.toUtc().toIso8601String(),
    };
  }
}

/// Stable capture failure codes exposed through extension bridge errors.
enum EditorRegionScreenshotFailureCode {
  /// A capture request is already waiting for user selection.
  busy,

  /// The user cancelled the selection.
  cancelled,

  /// The selected region had no useful area.
  emptySelection,

  /// The editor rendering surface is not currently available.
  unavailable,

  /// The encoded screenshot exceeded host-defined limits.
  sizeLimitExceeded,

  /// The bridge request payload is not supported.
  invalidRequest,

  /// The host failed to encode the selected region.
  encodingFailed,
}

/// Serialization helpers for [EditorRegionScreenshotFailureCode].
extension EditorRegionScreenshotFailureCodeSerialization
    on EditorRegionScreenshotFailureCode {
  /// Stable bridge error code.
  String get bridgeCode {
    switch (this) {
      case EditorRegionScreenshotFailureCode.busy:
        return 'capture-busy';
      case EditorRegionScreenshotFailureCode.cancelled:
        return 'capture-cancelled';
      case EditorRegionScreenshotFailureCode.emptySelection:
        return 'empty-selection';
      case EditorRegionScreenshotFailureCode.unavailable:
        return 'capture-unavailable';
      case EditorRegionScreenshotFailureCode.sizeLimitExceeded:
        return 'capture-size-limit-exceeded';
      case EditorRegionScreenshotFailureCode.invalidRequest:
        return 'invalid-capture-request';
      case EditorRegionScreenshotFailureCode.encodingFailed:
        return 'capture-encoding-failed';
    }
  }
}

/// Exception thrown for recoverable screenshot capture failures.
class EditorRegionScreenshotException implements Exception {
  /// Creates a screenshot capture exception.
  const EditorRegionScreenshotException({
    required this.code,
    required this.message,
  });

  /// Stable failure code.
  final EditorRegionScreenshotFailureCode code;

  /// Redacted user-facing failure message.
  final String message;

  @override
  String toString() {
    return 'EditorRegionScreenshotException(${code.bridgeCode}: $message)';
  }
}

/// Normalizes an arbitrary drag rectangle into a viewport-bounded region.
Rect normalizeEditorRegion({
  required Rect dragRect,
  required Size viewportSize,
}) {
  final Rect viewport = Offset.zero & viewportSize;
  final Rect normalizedDragRect = Rect.fromLTRB(
    dragRect.left < dragRect.right ? dragRect.left : dragRect.right,
    dragRect.top < dragRect.bottom ? dragRect.top : dragRect.bottom,
    dragRect.left < dragRect.right ? dragRect.right : dragRect.left,
    dragRect.top < dragRect.bottom ? dragRect.bottom : dragRect.top,
  );
  return normalizedDragRect.intersect(viewport);
}

/// Returns whether [region] is large enough to capture.
bool isNonEmptyScreenshotRegion(Rect region, {double minimumSize = 2.0}) {
  return region.width >= minimumSize && region.height >= minimumSize;
}

EditorRegionScreenshotSource _sourceFromJson(Object? value) {
  if (value == null || value == 'editor') {
    return EditorRegionScreenshotSource.editor;
  }
  throw const EditorRegionScreenshotException(
    code: EditorRegionScreenshotFailureCode.invalidRequest,
    message: 'Unsupported screenshot source.',
  );
}

EditorRegionScreenshotFormat _formatFromJson(Object? value) {
  if (value == null || value == 'image/png') {
    return EditorRegionScreenshotFormat.png;
  }
  throw const EditorRegionScreenshotException(
    code: EditorRegionScreenshotFailureCode.invalidRequest,
    message: 'Unsupported screenshot format.',
  );
}
