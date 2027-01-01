import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/document_model.dart';
import '../../core/persian.dart';

/// PDF export preserving page size, margins, header/footer and page numbers.
/// Persian text is shaped by the pdf package with the embedded Lalezar
/// font and RTL direction (verified visually + with pdftotext in tests).
abstract final class PdfExporter {
  static Future<Uint8List> build(
    WordDocumentModel doc, {
    required Uint8List regularFont,
    required Uint8List boldFont,
    Map<String, Uint8List> customFonts = const {},
  }) async {
    final regular = pw.Font.ttf(ByteData.view(regularFont.buffer));
    final bold = pw.Font.ttf(ByteData.view(boldFont.buffer));
    // User-added fonts («افزودن فونت»): embedded from their stored bytes
    // when a run names them; unknown families fall back to Lalezar.
    final embedded = <String, pw.Font>{
      for (final e in customFonts.entries)
        e.key: pw.Font.ttf(ByteData.view(e.value.buffer)),
    };
    final (wCm, hCm) = doc.page.pageCm;
    final format = PdfPageFormat(
      wCm * PdfPageFormat.cm,
      hCm * PdfPageFormat.cm,
      marginAll: doc.page.marginCm * PdfPageFormat.cm,
    );
    final pdf = pw.Document(title: doc.title, author: 'Data Word');
    var numberedIndex = 0;
    final widgets = <pw.Widget>[];
    for (final block in doc.blocks) {
      if (block.kind == BlockKind.numbered) {
        numberedIndex++;
      } else {
        numberedIndex = 0;
      }
      widgets.add(_blockWidget(block, regular, bold, numberedIndex, embedded));
    }
    pdf.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          pageFormat: format,
          textDirection: pw.TextDirection.rtl,
          buildBackground: doc.page.hasBorder
              ? (ctx) => _pageBorder(doc.page)
              : null,
        ),
        header: doc.page.headerText.trim().isEmpty
            ? null
            : (ctx) => pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 12),
                child: pw.SizedBox(
                  width: double.infinity,
                  child: pw.Text(
                    doc.page.headerText,
                    textDirection: pw.TextDirection.rtl,
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(
                      font: regular,
                      fontSize: 11,
                      color: PdfColor.fromHex('064E3B'),
                    ),
                  ),
                ),
              ),
        footer: (ctx) {
          final parts = <String>[
            if (doc.page.footerText.trim().isNotEmpty) doc.page.footerText,
            if (doc.page.showPageNumber)
              'صفحه ${Fa.digits(ctx.pageNumber)} از ${Fa.digits(ctx.pagesCount)}',
          ];
          if (parts.isEmpty) return pw.SizedBox();
          return pw.Padding(
            padding: const pw.EdgeInsets.only(top: 12),
            child: pw.SizedBox(
              width: double.infinity,
              child: pw.Text(
                parts.join('  |  '),
                textDirection: pw.TextDirection.rtl,
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(
                  font: regular,
                  fontSize: 10,
                  color: PdfColors.grey700,
                ),
              ),
            ),
          );
        },
        build: (ctx) => widgets,
      ),
    );
    return pdf.save();
  }

  static double _baseSize(BlockKind kind) => switch (kind) {
    BlockKind.heading1 => 20,
    BlockKind.heading2 => 17,
    BlockKind.heading3 => 15,
    _ => 13,
  };

  /// «کادربندی» frame drawn on every PDF page, inset inside the margin.
  static pw.Widget _pageBorder(PageSetup page) {
    final color = PdfColor.fromHex(page.borderColorHex.replaceAll('#', ''));
    final width =
        page.borderWidthPt *
        (page.borderStyle == PageBorderStyle.thick ? 2.5 : 1);
    pw.Widget frame(double inset, pw.Widget? child) => pw.Padding(
      padding: pw.EdgeInsets.all(inset),
      child: pw.Container(
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: color, width: width),
        ),
        child: child,
      ),
    );
    final inset = page.marginCm * PdfPageFormat.cm * 0.55;
    return pw.FullPage(
      ignoreMargins: true,
      child: page.borderStyle == PageBorderStyle.double
          ? frame(inset, frame(3.5, null))
          : frame(inset, null),
    );
  }

  static pw.Widget _blockWidget(
    DocBlock block,
    pw.Font regular,
    pw.Font bold,
    int numberedIndex,
    Map<String, pw.Font> embedded,
  ) {
    final isHeading =
        block.kind == BlockKind.heading1 ||
        block.kind == BlockKind.heading2 ||
        block.kind == BlockKind.heading3;
    final spans = <pw.InlineSpan>[];
    if (block.kind == BlockKind.bullet) {
      spans.add(
        pw.TextSpan(
          text: '•  ',
          style: pw.TextStyle(font: regular, fontSize: 13),
        ),
      );
    }
    if (block.kind == BlockKind.numbered) {
      spans.add(
        pw.TextSpan(
          text: '${Fa.digits(numberedIndex)}.  ',
          style: pw.TextStyle(font: regular, fontSize: 13),
        ),
      );
    }
    for (final run in block.runs) {
      spans.add(
        pw.TextSpan(
          text: run.text,
          style: pw.TextStyle(
            font:
                embedded[run.fontFamily] ??
                ((run.bold || isHeading) ? bold : regular),
            fontSize: run.fontSize ?? _baseSize(block.kind),
            fontStyle: run.italic ? pw.FontStyle.italic : pw.FontStyle.normal,
            decoration: run.underline ? pw.TextDecoration.underline : null,
            color: run.colorHex != null
                ? PdfColor.fromHex(run.colorHex!)
                : isHeading
                ? PdfColor.fromHex('064E3B')
                : PdfColors.black,
            background: run.highlightHex != null
                ? pw.BoxDecoration(color: PdfColor.fromHex(run.highlightHex!))
                : null,
          ),
        ),
      );
    }
    if (spans.isEmpty) {
      spans.add(
        pw.TextSpan(
          text: ' ',
          style: pw.TextStyle(font: regular),
        ),
      );
    }
    final align = switch (block.align) {
      BlockAlign.right => pw.TextAlign.right,
      BlockAlign.left => pw.TextAlign.left,
      BlockAlign.center => pw.TextAlign.center,
      BlockAlign.justify => pw.TextAlign.justify,
    };
    pw.Widget text = pw.RichText(
      text: pw.TextSpan(children: spans),
      textDirection: pw.TextDirection.rtl,
      textAlign: align,
      // pdf package lineSpacing is extra points between lines.
      textScaleFactor: 1,
    );
    if (block.kind == BlockKind.quote) {
      text = pw.Container(
        padding: const pw.EdgeInsets.only(right: 12, top: 4, bottom: 4),
        decoration: pw.BoxDecoration(
          border: pw.Border(
            right: pw.BorderSide(color: PdfColor.fromHex('C9A227'), width: 2.5),
          ),
        ),
        child: text,
      );
    }
    return pw.Padding(
      padding: pw.EdgeInsets.only(
        bottom: 8,
        right:
            (block.kind == BlockKind.bullet || block.kind == BlockKind.numbered)
            ? 18
            : 0,
      ),
      child: text,
    );
  }
}
