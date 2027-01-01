import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_quill/quill_delta.dart';

import '../../core/document_model.dart';

/// Converts between the app document model (blocks/runs, used for storage and
/// DOCX/PDF export) and flutter_quill's Delta (used for editing).
abstract final class QuillBridge {
  static Document toQuillDocument(WordDocumentModel doc) {
    final delta = Delta();
    for (final block in doc.blocks) {
      if (block.runs.isEmpty) {
        // keep an empty line
      } else {
        for (final run in block.runs) {
          if (run.text.isEmpty) continue;
          delta.insert(run.text, _runAttributes(run));
        }
      }
      delta.insert('\n', _blockAttributes(block));
    }
    if (delta.isEmpty) delta.insert('\n');
    return Document.fromDelta(delta);
  }

  static Map<String, dynamic>? _runAttributes(TextRun run) {
    final attrs = <String, dynamic>{};
    if (run.bold) attrs['bold'] = true;
    if (run.italic) attrs['italic'] = true;
    if (run.underline) attrs['underline'] = true;
    if (run.colorHex != null) attrs['color'] = '#${run.colorHex}';
    if (run.highlightHex != null) attrs['background'] = '#${run.highlightHex}';
    if (run.fontSize != null) attrs['size'] = run.fontSize;
    if (run.fontFamily != null) attrs['font'] = run.fontFamily;
    return attrs.isEmpty ? null : attrs;
  }

  static Map<String, dynamic> _blockAttributes(DocBlock block) {
    final attrs = <String, dynamic>{'direction': 'rtl'};
    switch (block.kind) {
      case BlockKind.heading1:
        attrs['header'] = 1;
      case BlockKind.heading2:
        attrs['header'] = 2;
      case BlockKind.heading3:
        attrs['header'] = 3;
      case BlockKind.quote:
        attrs['blockquote'] = true;
      case BlockKind.bullet:
        attrs['list'] = 'bullet';
      case BlockKind.numbered:
        attrs['list'] = 'ordered';
      case BlockKind.paragraph:
        break;
    }
    attrs['align'] = switch (block.align) {
      BlockAlign.right => 'right',
      BlockAlign.left => 'left',
      BlockAlign.center => 'center',
      BlockAlign.justify => 'justify',
    };
    if (block.lineHeight != 1.5) attrs['line-height'] = block.lineHeight;
    return attrs;
  }

  static List<DocBlock> fromQuillDocument(Document document) {
    final blocks = <DocBlock>[];
    var runs = <TextRun>[];
    for (final op in document.toDelta().toList()) {
      final data = op.data;
      if (data is! String) continue;
      final attrs = op.attributes ?? const <String, dynamic>{};
      var start = 0;
      while (true) {
        final nl = data.indexOf('\n', start);
        if (nl == -1) {
          final text = data.substring(start);
          if (text.isNotEmpty) runs.add(_runFrom(text, attrs));
          break;
        }
        final text = data.substring(start, nl);
        if (text.isNotEmpty) runs.add(_runFrom(text, attrs));
        blocks.add(_blockFrom(runs, attrs));
        runs = <TextRun>[];
        start = nl + 1;
        if (start >= data.length) break;
      }
    }
    if (runs.isNotEmpty) blocks.add(DocBlock(runs: runs));
    if (blocks.isEmpty) blocks.add(const DocBlock());
    return blocks;
  }

  static TextRun _runFrom(String text, Map<String, dynamic> attrs) {
    String? hex(Object? v) {
      if (v is! String) return null;
      final cleaned = v.replaceAll('#', '').toUpperCase();
      return cleaned.length == 6 ? cleaned : null;
    }

    final size = attrs['size'];
    return TextRun(
      text,
      bold: attrs['bold'] == true,
      italic: attrs['italic'] == true,
      underline: attrs['underline'] == true,
      colorHex: hex(attrs['color']),
      highlightHex: hex(attrs['background']),
      fontSize: size is num ? size.toDouble() : double.tryParse('$size'),
      fontFamily: attrs['font'] as String?,
    );
  }

  static DocBlock _blockFrom(List<TextRun> runs, Map<String, dynamic> attrs) {
    final kind = switch ((
      attrs['header'],
      attrs['blockquote'],
      attrs['list'],
    )) {
      (1, _, _) => BlockKind.heading1,
      (2, _, _) => BlockKind.heading2,
      (3, _, _) => BlockKind.heading3,
      (_, true, _) => BlockKind.quote,
      (_, _, 'bullet') => BlockKind.bullet,
      (_, _, 'ordered') => BlockKind.numbered,
      _ => BlockKind.paragraph,
    };
    final align = switch (attrs['align']) {
      'left' => BlockAlign.left,
      'center' => BlockAlign.center,
      'justify' => BlockAlign.justify,
      _ => BlockAlign.right,
    };
    final lh = attrs['line-height'];
    return DocBlock(
      kind: kind,
      align: align,
      runs: runs,
      lineHeight: lh is num ? lh.toDouble() : 1.5,
    );
  }
}
