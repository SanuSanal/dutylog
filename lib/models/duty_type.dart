import 'package:flutter/material.dart';

/// How each duty type looks: the colour of the sky at that time of day.
enum DutyType {
  morning('M', 'Morning', 'Morning duty', Icons.free_breakfast_rounded,
      Color(0xFFFFC857), Color(0xFF3A2800)),
  day('D', 'Day', 'Day duty', Icons.wb_sunny_rounded, Color(0xFF9AD0F0),
      Color(0xFF08324D)),
  evening('E', 'Evening', 'Evening duty', Icons.wb_twilight_rounded,
      Color(0xFFF2896B), Color(0xFF3B1006)),
  night('N', 'Night', 'Night duty', Icons.bedtime_rounded, Color(0xFF27306B),
      Color(0xFFFFFFFF)),
  off('O', 'Off', 'Off day', Icons.weekend_rounded, Color(0xFFDDE7CF),
      Color(0xFF26351F));

  const DutyType(this.code, this.shortLabel, this.label, this.icon, this.color,
      this.onColor);

  /// As stored in the database.
  final String code;
  final String shortLabel;
  final String label;
  final IconData icon;
  final Color color;

  /// For text and icons on [color].
  final Color onColor;

  /// The same landscape at this time of day.
  String get scene => 'assets/scenes/$name.svg';

  /// A day without an entry (null) counts as off.
  static DutyType fromCode(String? code) =>
      values.firstWhere((type) => type.code == code, orElse: () => off);
}
