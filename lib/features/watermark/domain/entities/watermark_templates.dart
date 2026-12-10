import 'watermark_config.dart';

/// Built-in presets. Names are localized by id in the UI.
abstract final class WatermarkTemplates {
  static const ids = ['minimal', 'full', 'delivery', 'construction', 'attendance', 'inspection', 'realestate', 'security'];

  static WatermarkConfig apply(String id, WatermarkConfig base) {
    final keep = base.copyWith(templateId: id);
    switch (id) {
      case 'minimal':
        return keep.copyWith(
          fields: const [WatermarkField.dateTime],
          dateFormatId: 'iso24',
          fontScale: 0.024,
          position: WatermarkPosition.bottomRight,
          align: WatermarkAlign.right,
          backgroundColor: 0x55000000,
        );
      case 'delivery':
        return keep.copyWith(
          fields: const [
            WatermarkField.dateTime,
            WatermarkField.address,
            WatermarkField.note,
            WatermarkField.author,
          ],
          dateFormatId: 'dmy24',
          fontScale: 0.03,
          position: WatermarkPosition.bottomLeft,
          bold: true,
          backgroundColor: 0xB3000000,
        );
      case 'construction':
        return keep.copyWith(
          fields: const [
            WatermarkField.project,
            WatermarkField.dateTime,
            WatermarkField.coordinates,
            WatermarkField.address,
            WatermarkField.altitude,
            WatermarkField.compass,
            WatermarkField.note,
          ],
          dateFormatId: 'dmy24',
          fontScale: 0.026,
          position: WatermarkPosition.bottomLeft,
          backgroundColor: 0xB31B3A57,
        );
      case 'attendance':
        return keep.copyWith(
          fields: const [
            WatermarkField.author,
            WatermarkField.dateTime,
            WatermarkField.timezone,
            WatermarkField.address,
          ],
          dateFormatId: 'weekday',
          fontScale: 0.03,
          position: WatermarkPosition.bottomCenter,
          align: WatermarkAlign.center,
          bold: true,
          backgroundColor: 0xB3000000,
        );
      case 'inspection':
        return keep.copyWith(
          fields: const [
            WatermarkField.project,
            WatermarkField.note,
            WatermarkField.dateTime,
            WatermarkField.author,
            WatermarkField.photoIndex,
          ],
          dateFormatId: 'dmy24',
          fontScale: 0.028,
          position: WatermarkPosition.bottomLeft,
          bold: true,
        );
      case 'realestate':
        return keep.copyWith(
          fields: const [
            WatermarkField.address,
            WatermarkField.coordinates,
            WatermarkField.dateTime,
            WatermarkField.note,
          ],
          dateFormatId: 'dmy24',
          fontScale: 0.027,
          position: WatermarkPosition.bottomLeft,
        );
      case 'security':
        return keep.copyWith(
          fields: const [
            WatermarkField.dateTime,
            WatermarkField.timezone,
            WatermarkField.coordinates,
            WatermarkField.compass,
            WatermarkField.author,
          ],
          dateFormatId: 'iso24',
          fontScale: 0.026,
          position: WatermarkPosition.bottomRight,
          align: WatermarkAlign.right,
          bold: true,
        );
      case 'full':
      default:
        return keep.copyWith(
          fields: const [
            WatermarkField.dateTime,
            WatermarkField.timezone,
            WatermarkField.coordinates,
            WatermarkField.address,
            WatermarkField.altitude,
            WatermarkField.compass,
            WatermarkField.note,
            WatermarkField.project,
            WatermarkField.author,
          ],
          dateFormatId: 'dmy24',
          fontScale: 0.026,
          position: WatermarkPosition.bottomLeft,
          bold: false,
          backgroundColor: 0x99000000,
        );
    }
  }
}
