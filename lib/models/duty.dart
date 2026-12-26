class Duty {
  /// UTC midnight, to match the days `table_calendar` passes around.
  final DateTime date;
  final String type;
  final String comment;

  const Duty(this.date, this.type, this.comment);

  factory Duty.fromJson(Map<String, dynamic> json) => Duty(
        DateTime.parse('${json['date']}T00:00:00Z'),
        json['type'] as String,
        json['comment'] as String,
      );
}
