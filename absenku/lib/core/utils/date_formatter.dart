import 'package:intl/intl.dart';

class DateFormatter {
  static String formatTanggal(DateTime date) {
    return DateFormat('dd MMM yyyy').format(date);
  }

  static String formatJam(DateTime date) {
    return DateFormat('HH:mm').format(date);
  }
  
  static String formatLengkap(DateTime date) {
    return DateFormat('dd MMMM yyyy, HH:mm').format(date);
  }
}
