import 'package:modu_note/editor_core/infrastructure/persistence/ink_json.dart';
import 'package:modu_note/editor_core/domain/entities/ink_object_type.dart';
import 'package:modu_note/editor_core/domain/entities/ink_pdf_attachment.dart';
import 'package:modu_note/editor_core/domain/entities/ink_stroke.dart';

/// Persisted page object within a note document.
class InkPage {
  /// Creates a note page snapshot.
  InkPage({
    required this.id,
    required List<InkStroke> strokes,
    this.objectType = InkObjectType.page,
    this.pdfAttachment,
  }) : strokes = List<InkStroke>.unmodifiable(strokes);

  /// Stable page identifier.
  final String id;

  /// Persisted object type marker.
  final InkObjectType objectType;

  /// Committed strokes stored in order on the page.
  final List<InkStroke> strokes;

  /// Optional PDF background attachment for the page.
  final InkPdfAttachment? pdfAttachment;

  /// Returns a page with an appended stroke.
  InkPage appendStroke(InkStroke stroke) {
    final List<InkStroke> nextStrokes = <InkStroke>[...strokes, stroke];
    return copyWith(strokes: nextStrokes);
  }

  /// Returns a page with its last stroke removed.
  InkPage removeLastStroke() {
    final List<InkStroke> nextStrokes = List<InkStroke>.from(strokes)
      ..removeLast();
    return copyWith(strokes: nextStrokes);
  }

  /// Returns a page with updated fields.
  InkPage copyWith({
    List<InkStroke>? strokes,
    InkPdfAttachment? pdfAttachment,
    bool clearPdfAttachment = false,
  }) {
    return InkPage(
      id: id,
      objectType: objectType,
      strokes: strokes ?? this.strokes,
      pdfAttachment: clearPdfAttachment
          ? null
          : pdfAttachment ?? this.pdfAttachment,
    );
  }

  /// Converts the page into a JSON payload.
  JsonMap toJson() {
    return <String, Object?>{
      'id': id,
      'objectType': objectType.toJsonValue(),
      'strokes': strokes.map((InkStroke stroke) => stroke.toJson()).toList(),
      'pdfAttachment': pdfAttachment?.toJson(),
    };
  }

  /// Restores a page from a JSON payload.
  factory InkPage.fromJson(JsonMap json) {
    final List<InkStroke> strokes = jsonList(
      json['strokes'],
    ).map((Object? value) => InkStroke.fromJson(jsonMap(value))).toList();

    return InkPage(
      id: jsonString(json['id']),
      objectType: inkObjectTypeFromJson(json['objectType']),
      strokes: strokes,
      pdfAttachment: json['pdfAttachment'] == null
          ? null
          : InkPdfAttachment.fromJson(jsonMap(json['pdfAttachment'])),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is InkPage &&
        other.id == id &&
        other.objectType == objectType &&
        _listEquals<InkStroke>(other.strokes, strokes) &&
        other.pdfAttachment == pdfAttachment;
  }

  @override
  int get hashCode {
    return Object.hash(id, objectType, Object.hashAll(strokes), pdfAttachment);
  }
}

bool _listEquals<T>(List<T> left, List<T> right) {
  if (identical(left, right)) {
    return true;
  }
  if (left.length != right.length) {
    return false;
  }
  for (int index = 0; index < left.length; index += 1) {
    if (left[index] != right[index]) {
      return false;
    }
  }
  return true;
}
