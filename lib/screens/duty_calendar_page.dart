import 'dart:io';
import 'dart:ui' as ui;
import 'package:anjus_duties/models/duty.dart';
import 'package:anjus_duties/models/roster.dart';
import 'package:anjus_duties/service/duty_api.dart';
import 'package:anjus_duties/screens/error_loading_data_page.dart';
import 'package:anjus_duties/util/utils.dart';
import 'package:anjus_duties/widget/calendar_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

class DutyCalendarPage extends StatefulWidget {
  final Roster roster;
  const DutyCalendarPage({super.key, required this.roster});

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
    if (duties.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Duty not added.')),
      );
    }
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
      appBar: AppBar(
        title: const Text('Duty calendar'),
        actions: [
          Tooltip(
            message: 'Share duty calendar',
            child: IconButton(
              icon: const Icon(Icons.ios_share),
              onPressed: _isLoading || _error != null ? null : _captureAndShare,
            ),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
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
                      color: Colors.white,
                      padding: const EdgeInsets.only(top: 16.0),
                      child: Column(
                        children: [
                          _initializeLegend(),
                          CalendarWidget(
                            dayMarkers: _dayMarkers,
                            focusDate: _focusDate,
                            fetchData: _fetchData,
                            commentList: _commentList,
                            roster: widget.roster,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
    );
  }

  Widget _buildLegend(String label, Color color) {
    return Wrap(
      children: [
        Container(
          width: 16,
          height: 16,
          color: color,
        ),
        const SizedBox(width: 8),
        Text(label),
      ],
    );
  }

  _initializeLegend() {
    // Days without an entry are drawn as off days.
    final dutyTypes = {..._dayMarkers.values, 'O'};

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8.0),
      child: Wrap(
        spacing: 8.0,
        runSpacing: 5.0,
        direction: Axis.horizontal,
        alignment: WrapAlignment.center,
        children: [
          if (dutyTypes.contains('M'))
            _buildLegend('Morning duty', const Color(0xFF50C878)),
          if (dutyTypes.contains('E'))
            _buildLegend('Evening duty', const Color(0xFF808000)),
          if (dutyTypes.contains('D')) _buildLegend('Day duty', Colors.green),
          if (dutyTypes.contains('N')) _buildLegend('Night duty', Colors.grey),
          if (dutyTypes.contains('O')) _buildLegend('Off day', Colors.yellow),
        ],
      ),
    );
  }
}
