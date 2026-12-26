import 'package:intl/intl.dart';

String getMonthAndYearFromDate(DateTime date) =>
    DateFormat('MMMM, yyyy').format(date);

/// The calendar day of [date] as UTC midnight, ignoring its time zone.
DateTime dayOf(DateTime date) => DateTime.utc(date.year, date.month, date.day);

String toIsoDate(DateTime date) =>
    dayOf(date).toIso8601String().substring(0, 10);
