import 'package:flutter/material.dart';

const _bnDigits = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];

const _bnMonths = [
  'জানুয়ারি', 'ফেব্রুয়ারি', 'মার্চ', 'এপ্রিল', 'মে', 'জুন',
  'জুলাই', 'আগস্ট', 'সেপ্টেম্বর', 'অক্টোবর', 'নভেম্বর', 'ডিসেম্বর',
];

const _bnWeekdays = [
  'সোমবার', 'মঙ্গলবার', 'বুধবার', 'বৃহস্পতিবার', 'শুক্রবার', 'শনিবার', 'রবিবার',
];

/// "2026" -> "২০২৬"
String bnDigits(String input) {
  final b = StringBuffer();
  for (final ch in input.split('')) {
    final d = int.tryParse(ch);
    b.write(d == null ? ch : _bnDigits[d]);
  }
  return b.toString();
}

/// 2 Dec 2026 -> "বুধবার, ২ ডিসেম্বর ২০২৬"
String formatDate(DateTime d, {bool withWeekday = false}) {
  final s = '${bnDigits('${d.day}')} ${_bnMonths[d.month - 1]} ${bnDigits('${d.year}')}';
  return withWeekday ? '${_bnWeekdays[d.weekday - 1]}, $s' : s;
}

/// 19:30 -> "রাত ৭:৩০"
String formatTime(TimeOfDay t) {
  final h = t.hour;
  final String period;
  if (h >= 4 && h < 6) {
    period = 'ভোর';
  } else if (h >= 6 && h < 12) {
    period = 'সকাল';
  } else if (h >= 12 && h < 15) {
    period = 'দুপুর';
  } else if (h >= 15 && h < 18) {
    period = 'বিকাল';
  } else if (h >= 18 && h < 20) {
    period = 'সন্ধ্যা';
  } else {
    period = 'রাত';
  }
  final h12 = h % 12 == 0 ? 12 : h % 12;
  final mm = t.minute.toString().padLeft(2, '0');
  return '$period ${bnDigits('$h12:$mm')}';
}

/// Date only, without time.
DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

DateTime today() => dateOnly(DateTime.now());

/// "2026-12-02" (database format)
String ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// "19:30:00" (database format)
String hms(TimeOfDay t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:00';

/// Week as used in Bangladesh: Saturday to Friday.
DateTimeRange weekRange(DateTime day) {
  final d = dateOnly(day);
  // DateTime.weekday: Mon=1 ... Sat=6, Sun=7
  final daysSinceSaturday = (d.weekday - DateTime.saturday) % 7;
  final start = DateTime(d.year, d.month, d.day - daysSinceSaturday);
  final end = DateTime(start.year, start.month, start.day + 6);
  return DateTimeRange(start: start, end: end);
}

DateTimeRange monthRange(DateTime day) {
  final start = DateTime(day.year, day.month, 1);
  final end = DateTime(day.year, day.month + 1, 0);
  return DateTimeRange(start: start, end: end);
}
