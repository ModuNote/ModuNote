import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:modu_note/workbench/capture/editor_region_screenshot.dart';

/// Supplies optional editor metadata for screenshot capture results.
typedef EditorRegionScreenshotMetadataReader =
    ({String? documentId, String? pageId}) Function();

/// Encoded screenshot image data returned by a capture encoder.
class EncodedEditorRegionScreenshot {
  /// Creates encoded image data for one captured region.
  const EncodedEditorRegionScreenshot({
    required this.width,
    required this.height,
    required this.bytes,
  });

  /// Encoded image width in pixels.
  final int width;

  /// Encoded image height in pixels.
  final int height;

  /// Encoded PNG bytes.
  final Uint8List bytes;
}

/// Encodes one selected editor region as PNG bytes.
typedef EditorRegionScreenshotImageEncoder =
    Future<EncodedEditorRegionScreenshot> Function({
      required RenderRepaintBoundary boundary,
      required Rect region,
      required double pixelRatio,
    });

/// Coordinates user-driven editor region screenshot selection and capture.
class EditorRegionScreenshotController extends ChangeNotifier {
  /// Creates a screenshot controller.
  EditorRegionScreenshotController({
    EditorRegionScreenshotMetadataReader? metadataReader,
    DateTime Function()? now,
    EditorRegionScreenshotImageEncoder? imageEncoder,
    this.maxEncodedBytes = 5 * 1024 * 1024,
    this.pixelRatio = 1.0,
  }) : _metadataReader = metadataReader,
       _now = now ?? DateTime.now,
       _imageEncoder = imageEncoder ?? _encodeBoundaryRegion;

  /// Boundary key that must wrap the visible editor pixels.
  final GlobalKey repaintBoundaryKey = GlobalKey(
    debugLabel: 'editor-region-screenshot-boundary',
  );

  /// Maximum encoded PNG size accepted by the host.
  final int maxEncodedBytes;

  /// Pixel ratio used for captured images.
  final double pixelRatio;

  final EditorRegionScreenshotMetadataReader? _metadataReader;
  final DateTime Function() _now;
  final EditorRegionScreenshotImageEncoder _imageEncoder;
  Completer<EditorRegionScreenshot>? _pendingCapture;
  EditorRegionScreenshotRequest? _pendingRequest;
  Offset? _selectionStart;
  Offset? _selectionCurrent;

  /// Whether the user is currently selecting a screenshot region.
  bool get isSelecting {
    return _pendingCapture != null;
  }

  /// Current normalized preview region, if a drag is in progress.
  Rect? get previewRegion {
    final Offset? start = _selectionStart;
    final Offset? current = _selectionCurrent;
    final Size? viewportSize = _viewportSize();
    if (start == null || current == null || viewportSize == null) {
      return null;
    }
    return normalizeEditorRegion(
      dragRect: Rect.fromPoints(start, current),
      viewportSize: viewportSize,
    );
  }

  /// Starts a user-driven region screenshot request.
  Future<EditorRegionScreenshot> requestRegionScreenshot(
    EditorRegionScreenshotRequest request,
  ) {
    if (_pendingCapture != null) {
      throw const EditorRegionScreenshotException(
        code: EditorRegionScreenshotFailureCode.busy,
        message: 'A screenshot capture is already active.',
      );
    }
    _pendingRequest = request;
    _pendingCapture = Completer<EditorRegionScreenshot>();
    _selectionStart = null;
    _selectionCurrent = null;
    notifyListeners();
    return _pendingCapture!.future;
  }

  /// Starts or resets the visible drag region.
  void startSelection(Offset localPosition) {
    if (!isSelecting) {
      return;
    }
    _selectionStart = localPosition;
    _selectionCurrent = localPosition;
    notifyListeners();
  }

  /// Updates the visible drag region.
  void updateSelection(Offset localPosition) {
    if (!isSelecting || _selectionStart == null) {
      return;
    }
    _selectionCurrent = localPosition;
    notifyListeners();
  }

  /// Completes selection and captures the selected region.
  Future<void> completeSelection() async {
    final Completer<EditorRegionScreenshot>? pendingCapture = _pendingCapture;
    final EditorRegionScreenshotRequest? pendingRequest = _pendingRequest;
    final Rect? region = previewRegion;
    if (pendingCapture == null || pendingRequest == null) {
      return;
    }
    if (region == null || !isNonEmptyScreenshotRegion(region)) {
      _finishWithError(
        const EditorRegionScreenshotException(
          code: EditorRegionScreenshotFailureCode.emptySelection,
          message: 'Screenshot selection is empty.',
        ),
      );
      return;
    }
    try {
      final EditorRegionScreenshot screenshot = await _captureRegion(
        request: pendingRequest,
        region: region,
      );
      _finishWithResult(screenshot);
    } on EditorRegionScreenshotException catch (error) {
      _finishWithError(error);
    } catch (_) {
      _finishWithError(
        const EditorRegionScreenshotException(
          code: EditorRegionScreenshotFailureCode.encodingFailed,
          message: 'Screenshot encoding failed.',
        ),
      );
    }
  }

  /// Cancels the active selection request.
  void cancelSelection() {
    if (!isSelecting) {
      return;
    }
    _finishWithError(
      const EditorRegionScreenshotException(
        code: EditorRegionScreenshotFailureCode.cancelled,
        message: 'Screenshot selection was cancelled.',
      ),
    );
  }

  Future<EditorRegionScreenshot> _captureRegion({
    required EditorRegionScreenshotRequest request,
    required Rect region,
  }) async {
    final BuildContext? boundaryContext = repaintBoundaryKey.currentContext;
    final RenderObject? renderObject = boundaryContext?.findRenderObject();
    if (renderObject is! RenderRepaintBoundary) {
      throw const EditorRegionScreenshotException(
        code: EditorRegionScreenshotFailureCode.unavailable,
        message: 'Editor screenshot surface is unavailable.',
      );
    }
    final EncodedEditorRegionScreenshot encodedImage = await _imageEncoder(
      boundary: renderObject,
      region: region,
      pixelRatio: pixelRatio,
    );
    if (encodedImage.bytes.lengthInBytes > maxEncodedBytes) {
      throw const EditorRegionScreenshotException(
        code: EditorRegionScreenshotFailureCode.sizeLimitExceeded,
        message: 'Screenshot is larger than the host limit.',
      );
    }
    final DateTime createdAt = _now();
    final ({String? documentId, String? pageId})? metadata = _metadataReader
        ?.call();
    return EditorRegionScreenshot(
      captureId:
          'capture-${createdAt.toUtc().microsecondsSinceEpoch}-${base64Url.encode(encodedImage.bytes.take(6).toList())}',
      mimeType: request.format.bridgeValue,
      width: encodedImage.width,
      height: encodedImage.height,
      bytes: encodedImage.bytes,
      source: request.source,
      documentId: metadata?.documentId,
      pageId: metadata?.pageId,
      createdAt: createdAt,
    );
  }

  Size? _viewportSize() {
    final BuildContext? boundaryContext = repaintBoundaryKey.currentContext;
    final RenderObject? renderObject = boundaryContext?.findRenderObject();
    if (renderObject is RenderBox && renderObject.hasSize) {
      return renderObject.size;
    }
    return null;
  }

  void _finishWithResult(EditorRegionScreenshot screenshot) {
    final Completer<EditorRegionScreenshot>? pendingCapture = _pendingCapture;
    _clearPendingState();
    pendingCapture?.complete(screenshot);
  }

  void _finishWithError(EditorRegionScreenshotException error) {
    final Completer<EditorRegionScreenshot>? pendingCapture = _pendingCapture;
    _clearPendingState();
    pendingCapture?.completeError(error);
  }

  void _clearPendingState() {
    _pendingCapture = null;
    _pendingRequest = null;
    _selectionStart = null;
    _selectionCurrent = null;
    notifyListeners();
  }
}

/// Visible overlay that captures a drag rectangle for screenshots.
class EditorRegionScreenshotOverlay extends StatelessWidget {
  /// Creates a screenshot selection overlay.
  const EditorRegionScreenshotOverlay({super.key, required this.controller});

  /// Controller that owns the active selection request.
  final EditorRegionScreenshotController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (BuildContext context, Widget? child) {
        if (!controller.isSelecting) {
          return const SizedBox.shrink();
        }
        return Positioned.fill(
          child: GestureDetector(
            key: const Key('editor-region-screenshot-overlay'),
            behavior: HitTestBehavior.opaque,
            onPanStart: (DragStartDetails details) {
              controller.startSelection(details.localPosition);
            },
            onPanUpdate: (DragUpdateDetails details) {
              controller.updateSelection(details.localPosition);
            },
            onPanEnd: (_) {
              unawaited(controller.completeSelection());
            },
            onPanCancel: controller.cancelSelection,
            child: CustomPaint(
              painter: _EditorRegionScreenshotOverlayPainter(
                region: controller.previewRegion,
              ),
              child: Align(
                alignment: Alignment.topRight,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: FilledButton.tonalIcon(
                    key: const Key('editor-region-screenshot-cancel-button'),
                    onPressed: controller.cancelSelection,
                    icon: const Icon(Icons.close),
                    label: const Text('Cancel capture'),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _EditorRegionScreenshotOverlayPainter extends CustomPainter {
  const _EditorRegionScreenshotOverlayPainter({required this.region});

  final Rect? region;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint scrimPaint = Paint()..color = const Color(0x66000000);
    final Rect? selectedRegion = region;
    if (selectedRegion == null || selectedRegion.isEmpty) {
      canvas.drawRect(Offset.zero & size, scrimPaint);
      return;
    }
    canvas.saveLayer(Offset.zero & size, Paint());
    canvas.drawRect(Offset.zero & size, scrimPaint);
    canvas.drawRect(selectedRegion, Paint()..blendMode = BlendMode.clear);
    canvas.restore();
    final Paint borderPaint = Paint()
      ..color = const Color(0xFF2F80ED)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawRect(selectedRegion, borderPaint);
  }

  @override
  bool shouldRepaint(
    covariant _EditorRegionScreenshotOverlayPainter oldDelegate,
  ) {
    return oldDelegate.region != region;
  }
}

Future<EncodedEditorRegionScreenshot> _encodeBoundaryRegion({
  required RenderRepaintBoundary boundary,
  required Rect region,
  required double pixelRatio,
}) async {
  final ui.Image sourceImage = await boundary.toImage(pixelRatio: pixelRatio);
  ui.Image? croppedImage;
  try {
    final Size logicalSize = boundary.size;
    final double scaleX = sourceImage.width / logicalSize.width;
    final double scaleY = sourceImage.height / logicalSize.height;
    final Rect sourceRect = Rect.fromLTRB(
      region.left * scaleX,
      region.top * scaleY,
      region.right * scaleX,
      region.bottom * scaleY,
    );
    final int outputWidth = sourceRect.width.round().clamp(
      1,
      sourceImage.width,
    );
    final int outputHeight = sourceRect.height.round().clamp(
      1,
      sourceImage.height,
    );
    croppedImage = await _cropImage(
      sourceImage: sourceImage,
      sourceRect: sourceRect,
      outputWidth: outputWidth,
      outputHeight: outputHeight,
    );
    final ByteData? byteData = await croppedImage.toByteData(
      format: ui.ImageByteFormat.png,
    );
    if (byteData == null) {
      throw const EditorRegionScreenshotException(
        code: EditorRegionScreenshotFailureCode.encodingFailed,
        message: 'Screenshot PNG encoding failed.',
      );
    }
    return EncodedEditorRegionScreenshot(
      width: outputWidth,
      height: outputHeight,
      bytes: byteData.buffer.asUint8List(),
    );
  } finally {
    croppedImage?.dispose();
    sourceImage.dispose();
  }
}

Future<ui.Image> _cropImage({
  required ui.Image sourceImage,
  required Rect sourceRect,
  required int outputWidth,
  required int outputHeight,
}) async {
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  final Canvas canvas = Canvas(recorder);
  final Rect destination = Rect.fromLTWH(
    0,
    0,
    outputWidth.toDouble(),
    outputHeight.toDouble(),
  );
  canvas.drawImageRect(sourceImage, sourceRect, destination, Paint());
  final ui.Picture picture = recorder.endRecording();
  return picture.toImage(outputWidth, outputHeight);
}
