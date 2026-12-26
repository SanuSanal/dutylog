import 'package:anjus_duties/models/duty.dart';
import 'package:intl/intl.dart';

class DutyData {
  final String todaysDutyType;
  final String nextDuty;
  final String nextDutyType;

  /// The duty types of today and the six days after it.
  final List<String> week;

  const DutyData(
      this.todaysDutyType, this.nextDuty, this.nextDutyType, this.week);

  /// [duties] must be in date order. Days without an entry count as off.
  factory DutyData.fromDuties(List<Duty> duties, DateTime today) {
    final types = {for (final duty in duties) duty.date: duty.type};
    final week = [
      for (var i = 0; i < 7; i++) types[today.add(Duration(days: i))] ?? 'O'
    ];
    final todaysType = week.first;
    for (final duty in duties) {
      if (duty.date.isAfter(today) && duty.type != 'O') {
        return DutyData(
            todaysType,
            DateFormat('EEEE, MMMM d, yyyy').format(duty.date),
            duty.type,
            week);
      }
    }
    return DutyData(todaysType, 'No upcoming duty.', '', week);
  }
}
