import 'dart:async';
import 'dart:io';

import 'package:anjus_duties/screens/data_loading_page.dart';
import 'package:anjus_duties/screens/duty_page.dart';
import 'package:anjus_duties/screens/error_loading_data_page.dart';
import 'package:anjus_duties/screens/rosters_page.dart';
import 'package:anjus_duties/screens/user_not_added.dart';
import 'package:anjus_duties/models/duty_data.dart';
import 'package:anjus_duties/models/roster.dart';
import 'package:anjus_duties/service/auth_service.dart';
import 'package:anjus_duties/service/duty_api.dart';
import 'package:anjus_duties/service/local_storage_service.dart';
import 'package:anjus_duties/util/utils.dart';
import 'package:app_autoupdate/app_autoupdate.dart';
import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:screenshot/screenshot.dart';
import 'package:share_plus/share_plus.dart';

/// How far ahead to look for the next duty. The API allows at most 100 days.
const _daysAhead = 60;

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  HomePageState createState() => HomePageState();
}

class HomePageState extends State<HomePage> {
  late AppLinks _appLinks;
  StreamSubscription<Uri>? _linkSubscription;

  String _appVersion = '';
  Future<DutyData>? _dutyData;
  List<Roster> _rosters = [];
  int _selected = 0;

  final ScreenshotController _screenshotController = ScreenshotController();

  @override
  void initState() {
    super.initState();
    _initDeepLinks();
    _loadAppVersion();
    _loadRosters();
  }

  @override
  void dispose() {
    _linkSubscription?.cancel();
    super.dispose();
  }

  void _initDeepLinks() {
    _appLinks = AppLinks();

    _linkSubscription = _appLinks.uriLinkStream.listen((uri) async {
      final shared = rosterFromShareLink(uri);
      if (shared == null) return;
      await saveRosters(addSharedRoster(await loadRosters(), shared));
      await _reloadRosters(select: shared);
    });
  }

  Future<void> _loadRosters() async {
    await _reloadRosters();
    final home = _rosters.indexWhere((roster) => roster.isHome);
    if (home > 0) _select(home);

    if (await loadSessionToken() == null) return;
    try {
      await syncOwnedRosters();
    } on ApiException {
      return; // Keep showing the saved list.
    }
    await _reloadRosters();
  }

  /// Reads the saved rosters, staying on the current one if it still exists.
  Future<void> _reloadRosters({Roster? select}) async {
    final rosters = await loadRosters();
    if (!mounted) return;
    final current = _rosters.isEmpty ? null : _rosters[_selected];
    final target = select ?? current;
    final index =
        target == null ? -1 : rosters.indexWhere((r) => r.isSameAs(target));
    final isUnchanged =
        index != -1 && current != null && rosters[index].isSameAs(current);
    setState(() {
      _rosters = rosters;
      _selected = index == -1 ? 0 : index;
      if (!isUnchanged) _dutyData = _fetchDutyData();
    });
  }

  void _select(int index) {
    if (!mounted) return;
    setState(() {
      _selected = index;
      _dutyData = _fetchDutyData();
    });
  }

  Future<DutyData>? _fetchDutyData() {
    if (_rosters.isEmpty) return null;
    final today = dayOf(DateTime.now());
    final dutyData = DutyApi.instance
        .fetchDuties(_rosters[_selected], today,
            today.add(const Duration(days: _daysAhead)))
        .then((duties) => DutyData.fromDuties(duties, today));
    // The FutureBuilder shows errors, but may start listening after one occurs.
    dutyData.ignore();
    return dutyData;
  }

  Future<void> _toggleHomePage() async {
    if (_rosters.isEmpty) return;
    final selected = _rosters[_selected];
    await saveRosters([
      for (final roster in _rosters)
        roster.withHome(roster.isSameAs(selected) && !selected.isHome)
    ]);
    await _reloadRosters();
  }

  Future<void> _captureAndShare() async {
    try {
      final image = await _screenshotController.capture(
          delay: const Duration(milliseconds: 100));

      if (image != null) {
        final directory = await getTemporaryDirectory();
        final imagePath = File('${directory.path}/screenshot.png');
        await imagePath.writeAsBytes(image);

        await Share.shareXFiles([XFile(imagePath.path)],
            text: 'Here’s my duty for today.');
      }
    } catch (e) {
      // screenshot capture/share failed; nothing to do
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: RichText(
          text: TextSpan(
            text: _rosters.isEmpty
                ? "DutyLog "
                : "${_rosters[_selected].name}'s Duties ",
            style: const TextStyle(
              fontSize: 24,
              fontFamily: 'Acme',
              color: Colors.black,
            ),
            children: [
              if (_appVersion.isNotEmpty)
                TextSpan(
                  text: 'v$_appVersion',
                  style: const TextStyle(
                      fontSize: 14,
                      color: Colors.grey,
                      fontFeatures: [FontFeature.subscripts()]),
                ),
            ],
          ),
        ),
        actions: [
          Tooltip(
            message: 'Share duty',
            child: IconButton(
              icon: const Icon(Icons.ios_share),
              onPressed: _captureAndShare,
            ),
          ),
          Tooltip(
            message: 'Set as home',
            child: IconButton(
              icon: _rosters.isNotEmpty && _rosters[_selected].isHome
                  ? const Icon(Icons.star_rounded)
                  : const Icon(Icons.star_border_rounded),
              onPressed: _toggleHomePage,
            ),
          ),
          Tooltip(
            message: 'Duty rosters',
            child: IconButton(
              icon: const Icon(Icons.person_add_alt_1_rounded),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const RostersPage()),
                ).then((_) => _reloadRosters());
              },
            ),
          ),
        ],
      ),
      body: GestureDetector(
        // Also catch swipes on empty areas, such as around an error message.
        behavior: HitTestBehavior.opaque,
        onHorizontalDragEnd: (DragEndDetails details) {
          final velocity = details.primaryVelocity!;
          if (velocity == 0 || _rosters.length < 2) return;
          _select((_selected + (velocity > 0 ? -1 : 1)) % _rosters.length);
        },
        child: Screenshot(
          controller: _screenshotController,
          child: Stack(
            children: [
              _rosters.isEmpty
                  ? const UserNotAdded()
                  : FutureBuilder<DutyData>(
                      future: _dutyData,
                      builder: (BuildContext context,
                          AsyncSnapshot<DutyData> snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return const DataLoadingPage(
                            message: 'Loading data, please wait...',
                          );
                        } else if (snapshot.hasError) {
                          return ErrorLoadingDataPage(
                            errorMessage: snapshot.error is ApiException
                                ? '${snapshot.error}'
                                : 'Failed to load data. Tap reload.',
                            onReload: _reloadData,
                          );
                        } else if (snapshot.hasData) {
                          DutyData dutyData = snapshot.data!;
                          return DutyPage(
                              todaysDutyType: dutyData.todaysDutyType,
                              nextDuty: dutyData.nextDuty,
                              nextDutyType: dutyData.nextDutyType,
                              roster: _rosters[_selected]);
                        } else {
                          return ErrorLoadingDataPage(
                            errorMessage:
                                'Failed to load data. Click reload. \n Contact developer.',
                            onReload: _reloadData,
                          );
                        }
                      },
                    ),
              const AppUpdateWidget(
                owner: 'SanuSanal',
                repo: 'dutylog',
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _reloadData() => _select(_selected);

  Future<void> _loadAppVersion() async {
    PackageInfo packageInfo = await PackageInfo.fromPlatform();
    if (!mounted) return;
    setState(() {
      _appVersion = packageInfo.version;
    });
  }
}
