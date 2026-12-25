import 'package:anjus_duties/models/duty_data.dart';
import 'package:anjus_duties/models/duty_type.dart';
import 'package:anjus_duties/models/roster.dart';
import 'package:anjus_duties/screens/duty_calendar_page.dart';
import 'package:anjus_duties/widget/illustrated_page.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class DutyPage extends StatelessWidget {
  final DutyData dutyData;
  final Roster roster;

  const DutyPage({super.key, required this.dutyData, required this.roster});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final hasDuties = dutyData.todaysDutyType.isNotEmpty;
    final today = DutyType.fromCode(dutyData.todaysDutyType);
    final (image, alignment) = switch (today) {
      DutyType.night => ('night_background', Alignment.topCenter),
      DutyType.off => ('relaxing_background', const Alignment(0, 0.7)),
      _ => ('day_background', const Alignment(0, -0.7)),
    };

    return IllustratedPage(
      image: 'assets/images/$image.jpg',
      imageAlignment: alignment,
      color: today.color,
      onColor: today.onColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Today, ${DateFormat('EEEE d MMMM').format(DateTime.now())}',
            style: text.titleMedium?.copyWith(color: today.onColor),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text(
                  hasDuties ? today.label : 'Not added',
                  style: text.displaySmall
                      ?.copyWith(color: today.onColor, fontSize: 40),
                ),
              ),
              if (hasDuties) Icon(today.icon, size: 44, color: today.onColor),
            ],
          ),
          const SizedBox(height: 16),
          if (dutyData.nextDutyType.isNotEmpty)
            Text(
              'Next: ${DutyType.fromCode(dutyData.nextDutyType).label}',
              style: text.titleMedium
                  ?.copyWith(color: today.onColor, fontWeight: FontWeight.w700),
            ),
          Text(dutyData.nextDuty,
              style: text.bodyLarge?.copyWith(color: today.onColor)),
          if (dutyData.week.isNotEmpty) ...[
            const SizedBox(height: 20),
            _WeekStrip(week: dutyData.week, outline: today.onColor),
          ],
          const SizedBox(height: 20),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: today.onColor,
              foregroundColor: today.color,
            ),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (context) => DutyCalendarPage(roster: roster)),
            ),
            icon: const Icon(Icons.calendar_month_rounded),
            label: const Text('Open calendar'),
          ),
        ],
      ),
    );
  }
}

/// Today and the six days after it, each in its duty's colour.
class _WeekStrip extends StatelessWidget {
  final List<String> week;
  final Color outline;

  const _WeekStrip({required this.week, required this.outline});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return Row(
      children: [
        for (final (index, code) in week.indexed) ...[
          if (index > 0) const SizedBox(width: 6),
          Expanded(
            child: _buildDay(DateTime(now.year, now.month, now.day + index),
                DutyType.fromCode(code)),
          ),
        ],
      ],
    );
  }

  Widget _buildDay(DateTime day, DutyType type) {
    return Semantics(
      label: '${DateFormat('EEEE d').format(day)}, ${type.label}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: type.color,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: outline.withValues(alpha: 0.35)),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            children: [
              Text(DateFormat('E').format(day),
                  style: TextStyle(fontSize: 12, color: type.onColor)),
              const SizedBox(height: 4),
              Icon(type.icon, size: 20, color: type.onColor),
            ],
          ),
        ),
      ),
    );
  }
}
