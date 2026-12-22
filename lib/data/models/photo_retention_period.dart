enum PhotoRetentionPeriod {
  oneWeek('1 week', weeks: 1),
  twoWeeks('2 weeks', weeks: 2),
  threeWeeks('3 weeks', weeks: 3),
  oneMonth('1 month', months: 1),
  twoMonths('2 months', months: 2),
  threeMonths('3 months', months: 3),
  fourMonths('4 months', months: 4),
  fiveMonths('5 months', months: 5),
  sixMonths('6 months', months: 6);

  const PhotoRetentionPeriod(this.label, {this.weeks = 0, this.months = 0});

  final String label;
  final int weeks;
  final int months;

  DateTime cutoffFrom(DateTime date) {
    if (weeks > 0) return date.subtract(Duration(days: weeks * 7));

    final targetMonth = date.month - months;
    final lastDay = DateTime(date.year, targetMonth + 1, 0).day;
    final targetDay = date.day > lastDay ? lastDay : date.day;
    return DateTime(
      date.year,
      targetMonth,
      targetDay,
      date.hour,
      date.minute,
      date.second,
      date.millisecond,
      date.microsecond,
    );
  }

  static PhotoRetentionPeriod fromStorage(String value) {
    return PhotoRetentionPeriod.values.firstWhere(
      (period) => period.name == value,
      orElse: () =>
          throw FormatException('Unknown photo retention period: $value'),
    );
  }
}
