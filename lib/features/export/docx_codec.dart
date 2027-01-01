import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

import '../../core/document_model.dart';

/// Real .docx (OOXML) reader/writer with Persian RTL support:
/// paragraphs carry w:bidi, runs carry w:rtl + complex-script font/size,
/// so Word opens the file right-to-left with correct shaping.
///
/// This is the practical engine until the WordCraft Rust crates are wired
/// over FFI (see docs/ENGINE_STATUS.md). The user's original file is only
/// read, never modified; editing happens on the imported working copy.
abstract final class DocxCodec {
  static const _w =
      'http://schemas.openxmlformats.org/wordprocessingml/2006/main';
  static const _r =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships';

  // ---------------------------------------------------------------- writer
  static Uint8List write(WordDocumentModel doc) {
    final archive = Archive();
    void add(String name, String content) {
      final bytes = utf8.encode(content);
      archive.addFile(ArchiveFile(name, bytes.length, bytes));
    }

    final hasHeader = doc.page.headerText.trim().isNotEmpty;
    final hasFooter =
        doc.page.footerText.trim().isNotEmpty || doc.page.showPageNumber;

    add('[Content_Types].xml', _contentTypes(hasHeader, hasFooter));
    add('_rels/.rels', _rootRels);
    add('word/_rels/document.xml.rels', _documentRels(hasHeader, hasFooter));
    add('word/styles.xml', _styles);
    add('word/numbering.xml', _numbering);
    add('word/document.xml', _documentXml(doc, hasHeader, hasFooter));
    if (hasHeader) add('word/header1.xml', _headerXml(doc.page.headerText));
    if (hasFooter) {
      add(
        'word/footer1.xml',
        _footerXml(doc.page.footerText, doc.page.showPageNumber),
      );
    }
    add('docProps/core.xml', _coreProps(doc.title));
    return Uint8List.fromList(ZipEncoder().encode(archive));
  }

  static String _esc(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;');

  static String _contentTypes(bool header, bool footer) =>
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
<Default Extension="xml" ContentType="application/xml"/>
<Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>
<Override PartName="/word/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/>
<Override PartName="/word/numbering.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.numbering+xml"/>
${header ? '<Override PartName="/word/header1.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.header+xml"/>' : ''}
${footer ? '<Override PartName="/word/footer1.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.footer+xml"/>' : ''}
<Override PartName="/docProps/core.xml" ContentType="application/vnd.openxmlformats-package.core-properties+xml"/>
</Types>''';

  static const _rootRels =
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>
<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/package/2006/relationships/metadata/core-properties" Target="docProps/core.xml"/>
</Relationships>''';

  static String _documentRels(bool header, bool footer) =>
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>
<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/numbering" Target="numbering.xml"/>
${header ? '<Relationship Id="rId3" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/header" Target="header1.xml"/>' : ''}
${footer ? '<Relationship Id="rId4" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/footer" Target="footer1.xml"/>' : ''}
</Relationships>''';

  static String _coreProps(String title) =>
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<cp:coreProperties xmlns:cp="http://schemas.openxmlformats.org/package/2006/metadata/core-properties" xmlns:dc="http://purl.org/dc/elements/1.1/">
<dc:title>${_esc(title)}</dc:title><dc:creator>Data Word</dc:creator>
</cp:coreProperties>''';

  static final _styles =
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:styles xmlns:w="$_w">
<w:docDefaults><w:rPrDefault><w:rPr>
<w:rFonts w:ascii="Lalezar" w:hAnsi="Lalezar" w:cs="Lalezar"/>
<w:sz w:val="28"/><w:szCs w:val="28"/><w:rtl/>
<w:lang w:val="fa-IR" w:bidi="fa-IR"/>
</w:rPr></w:rPrDefault>
<w:pPrDefault><w:pPr><w:bidi/><w:spacing w:after="160" w:line="360" w:lineRule="auto"/></w:pPr></w:pPrDefault>
</w:docDefaults>
<w:style w:type="paragraph" w:default="1" w:styleId="Normal">
<w:name w:val="Normal"/><w:qFormat/>
<w:pPr><w:bidi/><w:jc w:val="right"/></w:pPr>
<w:rPr><w:rFonts w:ascii="Lalezar" w:hAnsi="Lalezar" w:cs="Lalezar"/><w:sz w:val="28"/><w:szCs w:val="28"/><w:rtl/></w:rPr>
</w:style>
${_headingStyle(1, 40)}
${_headingStyle(2, 34)}
${_headingStyle(3, 30)}
<w:style w:type="paragraph" w:styleId="Quote">
<w:name w:val="Quote"/><w:basedOn w:val="Normal"/><w:qFormat/>
<w:pPr><w:bidi/><w:ind w:right="567"/><w:pBdr><w:right w:val="single" w:sz="18" w:space="8" w:color="C9A227"/></w:pBdr></w:pPr>
<w:rPr><w:i/><w:iCs/><w:color w:val="064E3B"/></w:rPr>
</w:style>
</w:styles>''';

  static String _headingStyle(int level, int halfPoints) =>
      '''<w:style w:type="paragraph" w:styleId="Heading$level">
<w:name w:val="heading $level"/><w:basedOn w:val="Normal"/><w:next w:val="Normal"/><w:qFormat/>
<w:pPr><w:bidi/><w:keepNext/><w:spacing w:before="360" w:after="160"/><w:outlineLvl w:val="${level - 1}"/></w:pPr>
<w:rPr><w:rFonts w:ascii="Lalezar" w:hAnsi="Lalezar" w:cs="Lalezar"/>
<w:b/><w:bCs/><w:color w:val="064E3B"/><w:sz w:val="$halfPoints"/><w:szCs w:val="$halfPoints"/><w:rtl/></w:rPr>
</w:style>''';

  static const _numbering =
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:numbering xmlns:w="$_w">
<w:abstractNum w:abstractNumId="0">
<w:lvl w:ilvl="0"><w:start w:val="1"/><w:numFmt w:val="bullet"/>
<w:lvlText w:val="•"/><w:lvlJc w:val="right"/>
<w:pPr><w:ind w:right="720" w:hanging="360"/></w:pPr>
<w:rPr><w:rFonts w:ascii="Lalezar" w:hAnsi="Lalezar" w:cs="Lalezar"/></w:rPr></w:lvl>
</w:abstractNum>
<w:abstractNum w:abstractNumId="1">
<w:lvl w:ilvl="0"><w:start w:val="1"/><w:numFmt w:val="decimal"/>
<w:lvlText w:val="%1."/><w:lvlJc w:val="right"/>
<w:pPr><w:ind w:right="720" w:hanging="360"/></w:pPr>
<w:rPr><w:rFonts w:ascii="Lalezar" w:hAnsi="Lalezar" w:cs="Lalezar"/></w:rPr></w:lvl>
</w:abstractNum>
<w:num w:numId="1"><w:abstractNumId w:val="0"/></w:num>
<w:num w:numId="2"><w:abstractNumId w:val="1"/></w:num>
</w:numbering>''';

  static int _cmToTwips(double cm) => (cm * 567).round();

  static String _documentXml(WordDocumentModel doc, bool header, bool footer) {
    final (wCm, hCm) = doc.page.pageCm;
    final margin = _cmToTwips(doc.page.marginCm);
    final body = StringBuffer();
    for (final block in doc.blocks) {
      body.write(_paragraphXml(block));
    }
    return '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:document xmlns:w="$_w" xmlns:r="$_r"><w:body>
$body<w:sectPr>
${header ? '<w:headerReference w:type="default" r:id="rId3"/>' : ''}
${footer ? '<w:footerReference w:type="default" r:id="rId4"/>' : ''}
<w:pgSz w:w="${_cmToTwips(wCm)}" w:h="${_cmToTwips(hCm)}"${doc.page.landscape ? ' w:orient="landscape"' : ''}/>
<w:pgMar w:top="$margin" w:right="$margin" w:bottom="$margin" w:left="$margin" w:header="720" w:footer="720"/>
${_pageBordersXml(doc.page)}<w:bidi/>
</w:sectPr></w:body></w:document>''';
  }

  /// «کادربندی» page frame as Word page borders (w:pgBorders).
  /// w:sz is in eighths of a point; thick doubles the chosen width.
  static String _pageBordersXml(PageSetup page) {
    if (!page.hasBorder) return '';
    final val = page.borderStyle == PageBorderStyle.double
        ? 'double'
        : 'single';
    final widthPt =
        page.borderWidthPt *
        (page.borderStyle == PageBorderStyle.thick ? 2.5 : 1);
    final sz = (widthPt * 8).round().clamp(2, 96);
    final color = _esc(page.borderColorHex.replaceAll('#', ''));
    String side(String name) =>
        '<w:$name w:val="$val" w:sz="$sz" w:space="12" w:color="$color"/>';
    return '<w:pgBorders w:offsetFrom="text">'
        '${side('top')}${side('left')}${side('bottom')}${side('right')}'
        '</w:pgBorders>\n';
  }

  static String _paragraphXml(DocBlock block) {
    final pPr = StringBuffer('<w:pPr>');
    final styleId = switch (block.kind) {
      BlockKind.heading1 => 'Heading1',
      BlockKind.heading2 => 'Heading2',
      BlockKind.heading3 => 'Heading3',
      BlockKind.quote => 'Quote',
      _ => null,
    };
    if (styleId != null) pPr.write('<w:pStyle w:val="$styleId"/>');
    if (block.kind == BlockKind.bullet || block.kind == BlockKind.numbered) {
      final numId = block.kind == BlockKind.bullet ? 1 : 2;
      pPr.write(
        '<w:numPr><w:ilvl w:val="0"/><w:numId w:val="$numId"/></w:numPr>',
      );
    }
    pPr.write('<w:bidi/>');
    final line = (block.lineHeight * 240).round();
    pPr.write('<w:spacing w:after="160" w:line="$line" w:lineRule="auto"/>');
    pPr.write(
      '<w:jc w:val="${switch (block.align) {
        BlockAlign.right => 'right',
        BlockAlign.left => 'left',
        BlockAlign.center => 'center',
        BlockAlign.justify => 'both',
      }}"/>',
    );
    pPr.write('</w:pPr>');
    final runs = block.runs.map(_runXml).join();
    return '<w:p>$pPr$runs</w:p>';
  }

  static String _runXml(TextRun run) {
    final font = run.fontFamily ?? 'Lalezar';
    final rPr = StringBuffer('<w:rPr>');
    rPr.write(
      '<w:rFonts w:ascii="${_esc(font)}" w:hAnsi="${_esc(font)}" w:cs="${_esc(font)}"/>',
    );
    if (run.bold) rPr.write('<w:b/><w:bCs/>');
    if (run.italic) rPr.write('<w:i/><w:iCs/>');
    if (run.underline) rPr.write('<w:u w:val="single"/>');
    if (run.colorHex != null) rPr.write('<w:color w:val="${run.colorHex}"/>');
    if (run.highlightHex != null) {
      rPr.write(
        '<w:shd w:val="clear" w:color="auto" w:fill="${run.highlightHex}"/>',
      );
    }
    if (run.fontSize != null) {
      final hp = (run.fontSize! * 2).round();
      rPr.write('<w:sz w:val="$hp"/><w:szCs w:val="$hp"/>');
    }
    rPr.write('<w:rtl/></w:rPr>');
    // Preserve tabs / line breaks inside a run.
    final parts = run.text.split('\n');
    final content = parts
        .map((p) => '<w:t xml:space="preserve">${_esc(p)}</w:t>')
        .join('<w:br/>');
    return '<w:r>$rPr$content</w:r>';
  }

  static String _headerXml(String text) =>
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:hdr xmlns:w="$_w"><w:p><w:pPr><w:bidi/><w:jc w:val="center"/></w:pPr>
${_runXml(TextRun(text, fontSize: 11, colorHex: '064E3B'))}</w:p></w:hdr>''';

  static String _footerXml(String text, bool pageNumber) {
    final runs = StringBuffer();
    if (text.trim().isNotEmpty) {
      runs.write(_runXml(TextRun(text, fontSize: 11, colorHex: '666666')));
      if (pageNumber) runs.write(_runXml(const TextRun('  |  ')));
    }
    if (pageNumber) {
      runs.write(
        '<w:r><w:rPr><w:rFonts w:cs="Lalezar"/><w:rtl/></w:rPr>'
        '<w:fldChar w:fldCharType="begin"/></w:r>'
        '<w:r><w:instrText xml:space="preserve"> PAGE </w:instrText></w:r>'
        '<w:r><w:fldChar w:fldCharType="end"/></w:r>',
      );
    }
    return '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:ftr xmlns:w="$_w"><w:p><w:pPr><w:bidi/><w:jc w:val="center"/></w:pPr>
$runs</w:p></w:ftr>''';
  }

  // ---------------------------------------------------------------- reader
  /// Parses .docx bytes into the working model. Throws [FormatException]
  /// with a Persian message when the file is not a readable Word document.
  static WordDocumentModel read(Uint8List bytes, {required String fileName}) {
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes);
    } catch (_) {
      throw const FormatException('این فایل یک سند Word معتبر نیست.');
    }
    String? part(String name) {
      for (final f in archive.files) {
        if (f.name == name) return utf8.decode(f.content as List<int>);
      }
      return null;
    }

    final documentXml = part('word/document.xml');
    if (documentXml == null) {
      throw const FormatException(
        'ساختار داخلی فایل Word خوانا نیست (document.xml پیدا نشد).',
      );
    }
    final numberingKinds = _parseNumbering(part('word/numbering.xml'));
    final root = XmlDocument.parse(documentXml).rootElement;
    final body = _child(root, 'body');
    if (body == null) {
      throw const FormatException('بدنه سند Word پیدا نشد.');
    }

    final blocks = <DocBlock>[];
    PageSetup page = const PageSetup();
    for (final node in body.childElements) {
      if (node.name.local == 'p') {
        blocks.add(_parseParagraph(node, numberingKinds));
      } else if (node.name.local == 'tbl') {
        // Tables are flattened to text lines so nothing is silently lost.
        for (final row in node.findAllElements('tr', namespaceUri: _w)) {
          final cells = row
              .findElements('tc', namespaceUri: _w)
              .map(
                (tc) => tc
                    .findAllElements('t', namespaceUri: _w)
                    .map((t) => t.innerText)
                    .join(' '),
              )
              .join(' | ');
          if (cells.trim().isNotEmpty) {
            blocks.add(DocBlock(runs: [TextRun(cells)]));
          }
        }
      } else if (node.name.local == 'sectPr') {
        page = _parseSection(node, part);
      }
    }
    if (blocks.isEmpty) blocks.add(const DocBlock());
    final now = DateTime.now();
    final title = fileName.replaceAll(
      RegExp(r'\.docx$', caseSensitive: false),
      '',
    );
    return WordDocumentModel(
      id: now.microsecondsSinceEpoch.toString(),
      title: title.isEmpty ? 'سند واردشده' : title,
      blocks: blocks,
      page: page,
      createdAt: now,
      updatedAt: now,
      sourceFileName: fileName,
    );
  }

  static XmlElement? _child(XmlElement parent, String local) {
    for (final e in parent.childElements) {
      if (e.name.local == local) return e;
    }
    return null;
  }

  static String? _val(XmlElement? e) =>
      e?.getAttribute('val', namespaceUri: _w) ?? e?.getAttribute('w:val');

  static Map<String, bool> _parseNumbering(String? xml) {
    // numId -> isBullet
    final result = <String, bool>{};
    if (xml == null) return result;
    try {
      final root = XmlDocument.parse(xml).rootElement;
      final abstractBullet = <String, bool>{};
      for (final abs in root.findElements('abstractNum', namespaceUri: _w)) {
        final id = abs.getAttribute('abstractNumId', namespaceUri: _w);
        final fmt = _val(
          abs.findAllElements('numFmt', namespaceUri: _w).firstOrNull,
        );
        if (id != null) abstractBullet[id] = fmt == 'bullet';
      }
      for (final num in root.findElements('num', namespaceUri: _w)) {
        final numId = num.getAttribute('numId', namespaceUri: _w);
        final absId = _val(_child(num, 'abstractNumId'));
        if (numId != null && absId != null) {
          result[numId] = abstractBullet[absId] ?? true;
        }
      }
    } catch (_) {
      // Numbering is best-effort; paragraphs still import as text.
    }
    return result;
  }

  static DocBlock _parseParagraph(
    XmlElement p,
    Map<String, bool> numberingKinds,
  ) {
    final pPr = _child(p, 'pPr');
    var kind = BlockKind.paragraph;
    var align = BlockAlign.right;
    var lineHeight = 1.5;
    if (pPr != null) {
      final style = _val(_child(pPr, 'pStyle')) ?? '';
      kind = switch (style) {
        'Heading1' || 'heading 1' => BlockKind.heading1,
        'Heading2' || 'heading 2' => BlockKind.heading2,
        'Heading3' || 'heading 3' => BlockKind.heading3,
        'Quote' || 'IntenseQuote' => BlockKind.quote,
        _ => BlockKind.paragraph,
      };
      final numPr = _child(pPr, 'numPr');
      if (numPr != null) {
        final numId = _val(_child(numPr, 'numId'));
        final bullet = numberingKinds[numId] ?? true;
        kind = bullet ? BlockKind.bullet : BlockKind.numbered;
      }
      align = switch (_val(_child(pPr, 'jc'))) {
        'left' => BlockAlign.left,
        'center' => BlockAlign.center,
        'both' || 'distribute' => BlockAlign.justify,
        _ => BlockAlign.right,
      };
      final spacing = _child(pPr, 'spacing');
      final line = int.tryParse(
        spacing?.getAttribute('line', namespaceUri: _w) ?? '',
      );
      if (line != null && line > 0) lineHeight = line / 240;
    }

    final runs = <TextRun>[];
    for (final r in p.findElements('r', namespaceUri: _w)) {
      final text = StringBuffer();
      for (final node in r.childElements) {
        if (node.name.local == 't') text.write(node.innerText);
        if (node.name.local == 'tab') text.write('\t');
        if (node.name.local == 'br') text.write('\n');
      }
      if (text.isEmpty) continue;
      final rPr = _child(r, 'rPr');
      bool flag(String name) {
        final e = rPr == null ? null : _child(rPr, name);
        if (e == null) return false;
        final v = _val(e);
        return v != 'false' && v != '0' && v != 'none';
      }

      final sz = int.tryParse(
        _val(rPr == null ? null : _child(rPr, 'szCs')) ??
            _val(rPr == null ? null : _child(rPr, 'sz')) ??
            '',
      );
      final color = _val(rPr == null ? null : _child(rPr, 'color'));
      final shd = rPr == null ? null : _child(rPr, 'shd');
      final fill = shd?.getAttribute('fill', namespaceUri: _w);
      final fonts = rPr == null ? null : _child(rPr, 'rFonts');
      runs.add(
        TextRun(
          text.toString(),
          bold: flag('b') || flag('bCs'),
          italic: flag('i') || flag('iCs'),
          underline: rPr != null && _child(rPr, 'u') != null,
          colorHex: (color != null && color.length == 6 && color != 'auto')
              ? color.toUpperCase()
              : null,
          highlightHex: (fill != null && fill.length == 6)
              ? fill.toUpperCase()
              : null,
          fontSize: sz == null ? null : sz / 2,
          fontFamily: fonts?.getAttribute('cs', namespaceUri: _w),
        ),
      );
    }
    return DocBlock(
      kind: kind,
      align: align,
      runs: runs,
      lineHeight: lineHeight,
    );
  }

  static PageSetup _parseSection(
    XmlElement sectPr,
    String? Function(String) part,
  ) {
    var setup = const PageSetup();
    final pgSz = _child(sectPr, 'pgSz');
    final w = int.tryParse(pgSz?.getAttribute('w', namespaceUri: _w) ?? '');
    final h = int.tryParse(pgSz?.getAttribute('h', namespaceUri: _w) ?? '');
    if (w != null && h != null) {
      final wCm = w / 567;
      final hCm = h / 567;
      final landscape = wCm > hCm;
      final short = landscape ? hCm : wCm;
      final kind = (short - 14.8).abs() < 1
          ? PageSizeKind.a5
          : (short - 21.59).abs() < 0.8
          ? PageSizeKind.letter
          : PageSizeKind.a4;
      setup = setup.copyWith(size: kind, landscape: landscape);
    }
    final pgMar = _child(sectPr, 'pgMar');
    final right = int.tryParse(
      pgMar?.getAttribute('right', namespaceUri: _w) ?? '',
    );
    if (right != null) {
      setup = setup.copyWith(marginCm: (right / 567).clamp(0.5, 5).toDouble());
    }
    String partText(String name) {
      final xml = part(name);
      if (xml == null) return '';
      try {
        return XmlDocument.parse(xml)
            .findAllElements('t', namespaceUri: _w)
            .map((t) => t.innerText)
            .join(' ')
            .trim();
      } catch (_) {
        return '';
      }
    }

    final pgBorders = _child(sectPr, 'pgBorders');
    final borderSide = pgBorders == null ? null : _child(pgBorders, 'top');
    final borderVal = borderSide?.getAttribute('val', namespaceUri: _w);
    if (borderVal != null && borderVal != 'nil' && borderVal != 'none') {
      final sz = int.tryParse(
        borderSide?.getAttribute('sz', namespaceUri: _w) ?? '',
      );
      final widthPt = sz == null ? 1.0 : sz / 8;
      setup = setup.copyWith(
        borderStyle: borderVal == 'double'
            ? PageBorderStyle.double
            : widthPt >= 2.5
            ? PageBorderStyle.thick
            : PageBorderStyle.single,
        borderColorHex:
            borderSide?.getAttribute('color', namespaceUri: _w) ?? '064E3B',
        borderWidthPt: widthPt.clamp(0.5, 3).toDouble(),
      );
    }
    final header = partText('word/header1.xml');
    final footer = partText('word/footer1.xml');
    setup = setup.copyWith(
      headerText: header,
      footerText: footer,
      showPageNumber: true,
    );
    return setup;
  }
}
