import 'package:intl/intl.dart';

/// Date/time patterns offered for the watermark.
class DateFormatOption {
  const DateFormatOption(this.id, this.pattern);
  final String id;
  final String pattern;
}

abstract final class WatermarkDateFormats {
  static const options = <DateFormatOption>[
    DateFormatOption('dmy24', 'dd/MM/yyyy HH:mm:ss'),
    DateFormatOption('iso24', 'yyyy-MM-dd HH:mm'),
    DateFormatOption('dmy12', 'dd/MM/yyyy hh:mm:ss a'),
    DateFormatOption('weekday', 'EEEE, dd/MM/yyyy HH:mm'),
    DateFormatOption('long', 'd MMMM yyyy HH:mm'),
    DateFormatOption('us12', 'MM/dd/yyyy hh:mm a'),
  ];

  static DateFormatOption byId(String id) =>
      options.firstWhere((o) => o.id == id, orElse: () => options.first);

  static String format(DateTime time, String id, {String? locale}) =>
      DateFormat(byId(id).pattern, locale).format(time);
}
