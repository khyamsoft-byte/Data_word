import 'package:flutter/services.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/document_model.dart';
import 'docx_codec.dart';
import 'export_file_stub.dart' if (dart.library.io) 'export_file_io.dart';
import 'pdf_exporter.dart';

/// Builds export bytes and hands them to save/share/print flows.
abstract final class ExportService {
  static Uint8List docxBytes(WordDocumentModel doc) => DocxCodec.write(doc);

  static Future<Uint8List> pdfBytes(WordDocumentModel doc) async {
    final regular = await rootBundle.load('assets/fonts/Vazirmatn-Regular.ttf');
    final bold = await rootBundle.load('assets/fonts/Vazirmatn-Bold.ttf');
    return PdfExporter.build(
      doc,
      regularFont: regular.buffer.asUint8List(),
      boldFont: bold.buffer.asUint8List(),
    );
  }

  static String _safeName(String title) {
    final cleaned = title.replaceAll(RegExp(r'[\\/:*?"<>|]'), ' ').trim();
    return cleaned.isEmpty ? 'سند' : cleaned;
  }

  /// Saves into the app exports folder; returns the file path.
  static Future<String> saveToFile(
    WordDocumentModel doc, {
    required bool pdf,
  }) async {
    final bytes = pdf ? await pdfBytes(doc) : docxBytes(doc);
    final ext = pdf ? 'pdf' : 'docx';
    return saveExportFile(bytes, '${_safeName(doc.title)}.$ext');
  }

  static Future<void> share(WordDocumentModel doc, {required bool pdf}) async {
    final bytes = pdf ? await pdfBytes(doc) : docxBytes(doc);
    final ext = pdf ? 'pdf' : 'docx';
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(
            bytes,
            name: '${_safeName(doc.title)}.$ext',
            mimeType: pdf ? 'application/pdf' : 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
          ),
        ],
        subject: doc.title,
      ),
    );
  }

  /// System print dialog with PDF preview (printing package).
  static Future<void> printPreview(WordDocumentModel doc) async {
    final bytes = await pdfBytes(doc);
    await Printing.layoutPdf(name: doc.title, onLayout: (_) async => bytes);
  }
}
