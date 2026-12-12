import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../domain/entities/photo_record.dart';

/// Localized texts for the report, resolved by the UI layer.
class PdfReportLabels {
  const PdfReportLabels({
    required this.title,
    required this.generatedAt,
    required this.pageOf,
    required this.dateTime,
    required this.address,
    required this.coordinates,
    required this.note,
    required this.size,
    required this.sha256,
    required this.noLocation,
  });

  final String title;
  final String generatedAt;
  final String Function(int page, int total) pageOf;
  final String dateTime;
  final String address;
  final String coordinates;
  final String note;
  final String size;
  final String sha256;
  final String noLocation;
}

/// Builds a PDF report: one photo per A4 page with its metadata and hash.
class PdfReportBuilder {
  const PdfReportBuilder({this.imageWidth = 1100});

  /// Photos are downscaled to this width before embedding to keep the file small.
  final int imageWidth;

  Future<String> build(List<PhotoRecord> photos, PdfReportLabels labels, {String? outputDir}) async {
    final regular = pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Regular.ttf'));
    final bold = pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Bold.ttf'));
    final doc = pw.Document(theme: pw.ThemeData.withFont(base: regular, bold: bold), compress: true);

    for (var i = 0; i < photos.length; i++) {
      final r = photos[i];
      final image = await _loadImage(r.path);
      doc.addPage(pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Text(labels.title, style: pw.TextStyle(font: bold, fontSize: 18)),
          pw.Text(labels.generatedAt, style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
          pw.SizedBox(height: 12),
          pw.Expanded(
            child: pw.Center(
              child: image == null
                  ? pw.Text('—')
                  : pw.Image(image, fit: pw.BoxFit.contain),
            ),
          ),
          pw.SizedBox(height: 12),
          _row(labels.dateTime, _fmt(r.takenAt), bold),
          _row(labels.address, r.address ?? labels.noLocation, bold),
          if (r.latitude != null)
            _row(labels.coordinates, '${r.latitude!.toStringAsFixed(6)}, ${r.longitude!.toStringAsFixed(6)}', bold),
          if (r.note.isNotEmpty) _row(labels.note, r.note, bold),
          _row(labels.size, '${r.width}×${r.height}  ·  ${(r.sizeBytes / 1048576).toStringAsFixed(1)} MB', bold),
          if (r.sha256 != null) _row(labels.sha256, r.sha256!, bold, small: true),
          pw.Spacer(),
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Text(labels.pageOf(i + 1, photos.length), style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
          ),
        ]),
      ));
    }

    final dir = outputDir ?? (await getTemporaryDirectory()).path;
    final name = 'Report_${DateTime.now().millisecondsSinceEpoch}.pdf';
    final file = File(p.join(dir, name));
    await file.writeAsBytes(await doc.save());
    return file.path;
  }

  pw.Widget _row(String label, String value, pw.Font bold, {bool small = false}) => pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 3),
        child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.SizedBox(width: 90, child: pw.Text(label, style: pw.TextStyle(font: bold, fontSize: 10))),
          pw.Expanded(child: pw.Text(value, style: pw.TextStyle(fontSize: small ? 7.5 : 10))),
        ]),
      );

  static String _fmt(DateTime t) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(t.day)}/${two(t.month)}/${t.year} ${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
  }

  /// Decodes at reduced size (never the full 50 MP bitmap) and embeds raw pixels.
  Future<pw.ImageProvider?> _loadImage(String path) => loadImage(path, imageWidth);

  /// Decodes [path] at [width] px and wraps it for the pdf package; null if unreadable.
  static Future<pw.ImageProvider?> loadImage(String path, int width) async {
    try {
      final bytes = await File(path).readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes, targetWidth: width);
      final frame = await codec.getNextFrame();
      final img = frame.image;
      final data = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
      final w = img.width;
      final h = img.height;
      img.dispose();
      codec.dispose();
      if (data == null) return null;
      return pw.RawImage(bytes: Uint8List.view(data.buffer), width: w, height: h);
    } catch (_) {
      return null;
    }
  }
}
