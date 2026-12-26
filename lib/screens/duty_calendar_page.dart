import 'dart:io';
import 'dart:ui' as ui;
import 'package:anjus_duties/models/duty.dart';
import 'package:anjus_duties/models/duty_type.dart';
import 'package:anjus_duties/models/roster.dart';
import 'package:anjus_duties/service/duty_api.dart';
import 'package:anjus_duties/screens/data_loading_page.dart';
import 'package:anjus_duties/screens/error_loading_data_page.dart';
import 'package:anjus_duties/util/utils.dart';
import 'package:anjus_duties/widget/calendar_widget.dart';
import 'package:anjus_duties/widget/top_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

class DutyCalendarPage extends StatefulWidget {
  final Roster roster;

  /// Called after a duty is saved, so that the page below can reload.
  final VoidCallback? onEdited;

  const DutyCalendarPage({super.key, required this.roster, this.onEdited});

  @override
  DutyCalendarPageState createState() => DutyCalendarPageState();
}

class DutyCalendarPageState extends State<DutyCalendarPage> {
  bool _isLoading = true;
  String? _error;
  late Map<DateTime, String> _dayMarkers;
  late List<Duty> _commentList;

  final ScrollController _scrollController = ScrollController();
  final _captureKey = GlobalKey();

  DateTime _focusDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  Future<void> _fetchData({DateTime? focusDay}) async {
    final day = focusDay ?? DateTime.now();
    setState(() {
      _isLoading = true;
      _error = null;
      _focusDate = day;
    });

    final List<Duty> duties;
    try {
      duties = await DutyApi.instance.fetchDuties(
          widget.roster,
          DateTime.utc(day.year, day.month, 1),
          DateTime.utc(day.year, day.month + 1, 0));
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = e.message;
      });
      return;
    }
    if (!mounted) return;

    setState(() {
      _dayMarkers = {for (final duty in duties) duty.date: duty.type};
      _commentList = [
        for (final duty in duties)
          if (duty.comment != '') duty
      ];
      _isLoading = false;
    });
  }

  Future<void> _captureAndShare() async {
    final originalOffset = _scrollController.offset;

    _scrollController.jumpTo(0);
    await Future.delayed(const Duration(milliseconds: 50));

    RenderRepaintBoundary boundary =
        _captureKey.currentContext!.findRenderObject() as RenderRepaintBoundary;

    final image = await boundary.toImage(pixelRatio: 3.0);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);

    if (byteData == null) return;

    final directory = await getTemporaryDirectory();
    final imagePath = File('${directory.path}/screenshot.png');
    await imagePath.writeAsBytes(byteData.buffer.asUint8List());

    final monthAndYear = getMonthAndYearFromDate(_focusDate);

    await Share.shareXFiles([XFile(imagePath.path)],
        text: 'Here’s my duty for the month $monthAndYear.');

    _scrollController.jumpTo(originalOffset);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: TopBar(
        title: "${widget.roster.displayName}'s calendar",
        actions: [
          BarButton(
            tooltip: 'Share duty calendar',
            icon: Icons.ios_share_rounded,
            onPressed: _isLoading || _error != null ? null : _captureAndShare,
          ),
        ],
      ),
      body: _isLoading
          ? const DataLoadingPage(message: 'Loading duties…')
          : _error != null
              ? ErrorLoadingDataPage(
                  errorMessage: _error!,
                  onReload: () => _fetchData(focusDay: _focusDate),
                )
              : SingleChildScrollView(
                  controller: _scrollController,
                  child: RepaintBoundary(
                    key: _captureKey,
                    child: Container(
                      // Shared as a picture, so it needs its own background.
                      color: Theme.of(context).colorScheme.surface,
                      padding: EdgeInsets.fromLTRB(
                          8, 16, 8, MediaQuery.paddingOf(context).bottom),
                      child: Column(
                        children: [
                          _buildHint(),
                          CalendarWidget(
                            dayMarkers: _dayMarkers,
                            focusDate: _focusDate,
                            fetchData: _fetchData,
                            commentList: _commentList,
                            roster: widget.roster,
                            legend: _buildLegend(),
                            onEdited: widget.onEdited,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
    );
  }

  Widget _buildHint() {
    final theme = Theme.of(context);
    final isEmpty = _dayMarkers.isEmpty;
    return Text(
      widget.roster.isOwned
          ? isEmpty
              ? 'Every day is off until you change it. Tap a day to add a duty.'
              : 'Tap a day to edit it'
          : isEmpty
              ? 'No duties this month'
              : 'View only',
      textAlign: TextAlign.center,
      style: theme.textTheme.bodyMedium
          ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
    );
  }

  Widget _buildLegend() {
    // Days without an entry are drawn as off days.
    final codes = {..._dayMarkers.values, 'O'};
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        alignment: WrapAlignment.center,
        children: [
          for (final type in DutyType.values)
            if (codes.contains(type.code))
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: type.color,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 6,
                  children: [
                    Icon(type.icon, size: 16, color: type.onColor),
                    Flexible(
                      child: Text(
                        type.label,
                        style: TextStyle(
                            fontWeight: FontWeight.w600, color: type.onColor),
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}
