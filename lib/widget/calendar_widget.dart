import 'package:anjus_duties/models/duty.dart';
import 'package:anjus_duties/models/duty_type.dart';
import 'package:anjus_duties/models/roster.dart';
import 'package:anjus_duties/screens/edit_duty_page.dart';
import 'package:anjus_duties/widget/comment_list_widget.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';

class CalendarWidget extends StatelessWidget {
  final Map<DateTime, String> dayMarkers;
  final List<Duty> commentList;
  final DateTime focusDate;
  final Future<void> Function({DateTime? focusDay}) fetchData;
  final Roster roster;
  final VoidCallback? onEdited;

  /// Shown between the month and its comments.
  final Widget legend;

  final DateTime _now = DateTime.now();

  CalendarWidget(
      {super.key,
      required this.dayMarkers,
      required this.focusDate,
      required this.fetchData,
      required this.commentList,
      required this.roster,
      required this.legend,
      this.onEdited});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final weekdayStyle = theme.textTheme.labelMedium!
        .copyWith(color: colors.onSurfaceVariant, fontWeight: FontWeight.w600);

    return Column(
      children: [
        TableCalendar(
          // One day either side of this month lets the arrows and swipes work.
          firstDay: DateTime(focusDate.year, focusDate.month, 0),
          lastDay: DateTime(focusDate.year, focusDate.month + 1, 1),
          focusedDay: focusDate,
          calendarFormat: CalendarFormat.month,
          availableCalendarFormats: const {CalendarFormat.month: ''},
          rowHeight: 58,
          daysOfWeekHeight: 28,
          headerStyle: HeaderStyle(
            titleCentered: true,
            titleTextStyle: theme.textTheme.titleLarge!,
            leftChevronIcon: Icon(Icons.chevron_left_rounded,
                color: colors.onSurface, semanticLabel: 'Previous month'),
            rightChevronIcon: Icon(Icons.chevron_right_rounded,
                color: colors.onSurface, semanticLabel: 'Next month'),
          ),
          daysOfWeekStyle: DaysOfWeekStyle(
              weekdayStyle: weekdayStyle, weekendStyle: weekdayStyle),
          calendarStyle: const CalendarStyle(
              isTodayHighlighted: false, outsideDaysVisible: false),
          onPageChanged: (focusedDay) => fetchData(focusDay: focusedDay),
          onDaySelected: (day, focusDay) async {
            if (!roster.isOwned) return;
            // A message left on screen would cover the Save button.
            ScaffoldMessenger.of(context).clearSnackBars();
            var result = await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => EditDutyPage(
                  editingDate: day,
                  dutyType: dayMarkers[day] ?? 'O',
                  comment: _getCommentForTheDay(day),
                  roster: roster,
                ),
              ),
            );
            if (result != null && result as bool && context.mounted) {
              fetchData(focusDay: focusDay);
              onEdited?.call();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Duty saved')),
              );
            }
          },
          calendarBuilders: CalendarBuilders(
            defaultBuilder: (context, date, _) => _buildDay(date, colors),
          ),
        ),
        legend,
        CommentListWidget(commentList: commentList),
      ],
    );
  }

  Widget _buildDay(DateTime date, ColorScheme colors) {
    final type = DutyType.fromCode(dayMarkers[date]);
    final isToday = isSameDay(date, _now);
    final hasComment = _getCommentForTheDay(date) != '';

    return Semantics(
      label: [
        DateFormat('EEEE d MMMM').format(date),
        type.label,
        if (isToday) 'today',
        if (hasComment) 'has a comment',
      ].join(', '),
      button: roster.isOwned,
      excludeSemantics: true,
      child: Container(
        margin: const EdgeInsets.all(2),
        padding: const EdgeInsets.all(2),
        // Today's ring sits outside the colour, so it shows on every duty.
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
              color: isToday ? colors.onSurface : Colors.transparent, width: 2),
        ),
        child: Container(
          decoration: BoxDecoration(
            color: type.color,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Stack(
            children: [
              Center(
                child: FittedBox(
                  child: Column(
                    children: [
                      Text(
                        '${date.day}',
                        style: TextStyle(
                          fontSize: 16,
                          height: 1.2,
                          color: type.onColor,
                          fontWeight:
                              isToday ? FontWeight.w800 : FontWeight.w600,
                        ),
                      ),
                      Icon(type.icon, size: 16, color: type.onColor),
                    ],
                  ),
                ),
              ),
              if (hasComment)
                Positioned(
                  top: 5,
                  right: 5,
                  child:
                      CircleAvatar(radius: 3.5, backgroundColor: type.onColor),
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _getCommentForTheDay(DateTime day) {
    for (final duty in commentList) {
      if (duty.date == day) return duty.comment;
    }
    return '';
  }
}
