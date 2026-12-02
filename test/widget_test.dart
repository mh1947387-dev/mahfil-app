import 'package:flutter_test/flutter_test.dart';
import 'package:mahfil_app/utils/bn_format.dart';

void main() {
  test('Bangla digits', () {
    expect(bnDigits('2026'), '২০২৬');
  });

  test('week range starts on Saturday', () {
    // 2 Dec 2026 is a Wednesday; the week is Sat 28 Nov - Fri 4 Dec.
    final range = weekRange(DateTime(2026, 12, 2));
    expect(range.start, DateTime(2026, 11, 28));
    expect(range.end, DateTime(2026, 12, 4));
  });
}
