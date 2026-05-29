import 'package:modu_note/editor_core/infrastructure/persistence/ink_json.dart';

/// Persisted PDF background attachment for a note page.
class InkPdfAttachment {
  /// Creates a PDF attachment snapshot.
  const InkPdfAttachment({required this.assetId, required this.pageNumber});

  /// Stable PDF asset identifier.
  final String assetId;

  /// Zero-based page number within the attached PDF asset.
  final int pageNumber;

  /// Converts the attachment into a JSON payload.
  JsonMap toJson() {
    return <String, Object?>{'assetId': assetId, 'pageNumber': pageNumber};
  }

  /// Restores a PDF attachment from a JSON payload.
  factory InkPdfAttachment.fromJson(JsonMap json) {
    return InkPdfAttachment(
      assetId: jsonString(json['assetId']),
      pageNumber: jsonInt(json['pageNumber']),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is InkPdfAttachment &&
        other.assetId == assetId &&
        other.pageNumber == pageNumber;
  }

  @override
  int get hashCode {
    return Object.hash(assetId, pageNumber);
  }
}
