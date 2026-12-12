import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../gallery/data/pdf_report_builder.dart';
import '../domain/device_entry.dart';
import 'device_log_store.dart';

/// Localized texts for the inventory report.
class InventoryPdfLabels {
  const InventoryPdfLabels({
    required this.title,
    required this.generatedAt,
    required this.totalDevices,
    required this.pageOf,
    required this.index,
    required this.time,
    required this.serial,
    required this.mac,
    required this.model,
    required this.note,
    required this.address,
    required this.coordinates,
    required this.noPhoto,
  });

  final String title;
  final String generatedAt;
  final String totalDevices;
  final String Function(int page, int total) pageOf;
  final String index;
  final String time;
  final String serial;
  final String mac;
  final String model;
  final String note;
  final String address;
  final String coordinates;
  final String noPhoto;
}

/// Inventory report: a summary table of every device, then one card per
/// device with its photo and details.
class InventoryPdfBuilder {
  const InventoryPdfBuilder();

  /// Builds the report and writes it to a temp file; returns the path.
  /// [photoPaths] maps a photo file name to its path on this device.
  Future<String> build({
    required String projectName,
    required List<DeviceEntry> entries,
    required Map<String, String> photoPaths,
    required InventoryPdfLabels labels,
  }) async {
    final bytes = await buildBytes(projectName: projectName, entries: entries, photoPaths: photoPaths, labels: labels);
    final dir = (await getTemporaryDirectory()).path;
    final file = File(p.join(dir, '${DeviceLogStore.safeName(projectName)}_report.pdf'));
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  /// The PDF itself, with no file or plugin access (used by tests).
  Future<List<int>> buildBytes({
    required String projectName,
    required List<DeviceEntry> entries,
    required Map<String, String> photoPaths,
    required InventoryPdfLabels labels,
  }) async {
    final regular = pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Regular.ttf'));
    final bold = pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Bold.ttf'));
    final doc = pw.Document(theme: pw.ThemeData.withFont(base: regular, bold: bold), compress: true);
    final fmt = DateFormat('dd/MM/yyyy HH:mm');

    // Photos are decoded one at a time, small, so memory stays flat.
    final cards = <pw.Widget>[];
    for (var i = 0; i < entries.length; i++) {
      final e = entries[i];
      final path = photoPaths[e.photoName];
      final image = path == null ? null : await PdfReportBuilder.loadImage(path, 700);
      cards.add(_card(i + 1, e, image, fmt, labels, bold));
    }

    pw.Widget cell(String t, {bool head = false}) => pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
          child: pw.Text(t, style: pw.TextStyle(fontSize: 8.5, font: head ? bold : null)),
        );

    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      footer: (c) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text(labels.pageOf(c.pageNumber, c.pagesCount), style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
      ),
      build: (_) => [
        pw.Text(projectName.isEmpty ? labels.title : '${labels.title}: $projectName', style: pw.TextStyle(font: bold, fontSize: 18)),
        pw.Text('${labels.generatedAt}  ·  ${labels.totalDevices}', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
        pw.SizedBox(height: 10),
        pw.Table(
          border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
          columnWidths: {
            0: const pw.FixedColumnWidth(26),
            1: const pw.FixedColumnWidth(74),
            2: const pw.FlexColumnWidth(2),
            3: const pw.FlexColumnWidth(2.2),
            4: const pw.FlexColumnWidth(2),
            5: const pw.FlexColumnWidth(2),
          },
          children: [
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: PdfColors.grey200),
              children: [
                cell(labels.index, head: true),
                cell(labels.time, head: true),
                cell(labels.serial, head: true),
                cell(labels.mac, head: true),
                cell(labels.model, head: true),
                cell(labels.note, head: true),
              ],
            ),
            for (var i = 0; i < entries.length; i++)
              pw.TableRow(children: [
                cell('${i + 1}'),
                cell(fmt.format(entries[i].takenAt)),
                cell(entries[i].serial),
                cell(entries[i].mac),
                cell(entries[i].model),
                cell(entries[i].note),
              ]),
          ],
        ),
        pw.SizedBox(height: 16),
        ...cards,
      ],
    ));

    return doc.save();
  }

  pw.Widget _card(int n, DeviceEntry e, pw.ImageProvider? image, DateFormat fmt, InventoryPdfLabels l, pw.Font bold) {
    pw.Widget line(String label, String value) => value.isEmpty
        ? pw.SizedBox()
        : pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 2),
            child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.SizedBox(width: 62, child: pw.Text(label, style: pw.TextStyle(font: bold, fontSize: 9))),
              pw.Expanded(child: pw.Text(value, style: const pw.TextStyle(fontSize: 9))),
            ]),
          );
    final coords = (e.latitude == null || e.longitude == null) ? '' : '${e.latitude!.toStringAsFixed(6)}, ${e.longitude!.toStringAsFixed(6)}';
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 8),
      padding: const pw.EdgeInsets.all(6),
      decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.grey400, width: 0.5)),
      child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.SizedBox(
          width: 170,
          height: 128,
          child: image == null ? pw.Center(child: pw.Text(l.noPhoto, style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600))) : pw.Image(image, fit: pw.BoxFit.contain),
        ),
        pw.SizedBox(width: 10),
        pw.Expanded(
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text('#$n', style: pw.TextStyle(font: bold, fontSize: 12)),
            pw.SizedBox(height: 4),
            line(l.serial, e.serial),
            line(l.mac, e.mac),
            line(l.model, e.model),
            line(l.time, fmt.format(e.takenAt)),
            line(l.note, e.note),
            line(l.address, e.address),
            line(l.coordinates, coords),
          ]),
        ),
      ]),
    );
  }
}
