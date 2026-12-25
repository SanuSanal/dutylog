import 'package:anjus_duties/models/duty.dart';
import 'package:intl/intl.dart';

class DutyData {
  /// Empty when no duties have been added yet.
  final String todaysDutyType;
  final String nextDuty;
  final String nextDutyType;

  const DutyData(this.todaysDutyType, this.nextDuty, this.nextDutyType);

  /// [duties] must be in date order. Days without an entry count as off,
  /// unless there are no entries at all.
  factory DutyData.fromDuties(List<Duty> duties, DateTime today) {
    if (duties.isEmpty) return const DutyData('', 'No duties added yet.', '');

    var todaysType = 'O';
    for (final duty in duties) {
      if (duty.date == today) {
        todaysType = duty.type;
      } else if (duty.date.isAfter(today) && duty.type != 'O') {
        return DutyData(todaysType,
            DateFormat('EEEE, MMMM d, yyyy').format(duty.date), duty.type);
      }
    }
    return DutyData(todaysType, 'No upcoming duty.', '');
  }
}
