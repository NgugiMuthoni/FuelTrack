import 'package:flutter_test/flutter_test.dart';
import 'package:fueltrack/data/models/photo_retention_period.dart';

void main() {
  test('weekly retention periods subtract the requested number of weeks', () {
    final now = DateTime(2026, 12, 22, 10);

    expect(
      PhotoRetentionPeriod.oneWeek.cutoffFrom(now),
      DateTime(2026, 12, 15, 10),
    );
    expect(
      PhotoRetentionPeriod.threeWeeks.cutoffFrom(now),
      DateTime(2026, 12, 1, 10),
    );
  });

  test('monthly retention clamps to the last day of shorter months', () {
    expect(
      PhotoRetentionPeriod.oneMonth.cutoffFrom(DateTime(2026, 3, 31, 10)),
      DateTime(2026, 2, 28, 10),
    );
    expect(
      PhotoRetentionPeriod.sixMonths.cutoffFrom(DateTime(2026, 8, 31, 10)),
      DateTime(2026, 2, 28, 10),
    );
  });

  test('retention period can be restored from its stored name', () {
    expect(
      PhotoRetentionPeriod.fromStorage('fourMonths'),
      PhotoRetentionPeriod.fourMonths,
    );
  });
}
