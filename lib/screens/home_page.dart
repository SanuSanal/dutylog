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

  Future<DutyData>? _dutyData;
  List<Roster> _rosters = [];
  int _selected = 0;

  final ScreenshotController _screenshotController = ScreenshotController();

  @override
  void initState() {
    super.initState();
    _initDeepLinks();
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

  Future<void> _openRosters() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const RostersPage()),
    );
    await _reloadRosters();
  }

  @override
  Widget build(BuildContext context) {
    final hasRosters = _rosters.isNotEmpty;
    final isHome = hasRosters && _rosters[_selected].isHome;
    return Scaffold(
      appBar: AppBar(
        title: Text(
            hasRosters ? "${_rosters[_selected].name}'s duties" : 'DutyLog'),
        actions: [
          if (hasRosters) ...[
            IconButton(
              tooltip: 'Share duty',
              icon: const Icon(Icons.ios_share_rounded),
              onPressed: _captureAndShare,
            ),
            IconButton(
              tooltip: isHome ? 'Remove as home' : 'Set as home',
              icon:
                  Icon(isHome ? Icons.star_rounded : Icons.star_border_rounded),
              onPressed: _toggleHomePage,
            ),
          ],
          IconButton(
            tooltip: 'Duty rosters',
            icon: const Icon(Icons.people_alt_rounded),
            onPressed: _openRosters,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          if (_rosters.length > 1)
            _RosterSwitcher(
                rosters: _rosters, selected: _selected, onSelected: _select),
          Expanded(
            child: GestureDetector(
              // Also catch swipes on empty areas, such as around an error
              // message.
              behavior: HitTestBehavior.opaque,
              onHorizontalDragEnd: (DragEndDetails details) {
                final velocity = details.primaryVelocity!;
                if (velocity == 0 || _rosters.length < 2) return;
                _select(
                    (_selected + (velocity > 0 ? -1 : 1)) % _rosters.length);
              },
              child: Screenshot(
                controller: _screenshotController,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    hasRosters
                        ? _buildDuties()
                        : UserNotAdded(onOpenRosters: _openRosters),
                    const AppUpdateWidget(
                      owner: 'SanuSanal',
                      repo: 'dutylog',
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDuties() {
    return FutureBuilder<DutyData>(
      future: _dutyData,
      builder: (BuildContext context, AsyncSnapshot<DutyData> snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const DataLoadingPage(message: 'Loading duties…');
        }
        if (snapshot.hasData) {
          return DutyPage(
              dutyData: snapshot.data!, roster: _rosters[_selected]);
        }
        return ErrorLoadingDataPage(
          errorMessage: snapshot.error is ApiException
              ? '${snapshot.error}'
              : 'Could not load duties.',
          onReload: _reloadData,
        );
      },
    );
  }

  void _reloadData() => _select(_selected);
}

/// Names every roster, so that switching doesn't depend on finding the swipe.
class _RosterSwitcher extends StatefulWidget {
  final List<Roster> rosters;
  final int selected;
  final ValueChanged<int> onSelected;

  const _RosterSwitcher(
      {required this.rosters,
      required this.selected,
      required this.onSelected});

  @override
  State<_RosterSwitcher> createState() => _RosterSwitcherState();
}

class _RosterSwitcherState extends State<_RosterSwitcher> {
  final _selectedKey = GlobalKey();

  @override
  void didUpdateWidget(_RosterSwitcher oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected == widget.selected) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final chip = _selectedKey.currentContext;
      if (chip == null) return;
      Scrollable.ensureVisible(chip,
          alignment: 0.5, duration: const Duration(milliseconds: 200));
    });
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Row(
          spacing: 8,
          children: [
            for (final (index, roster) in widget.rosters.indexed)
              ChoiceChip(
                key: index == widget.selected ? _selectedKey : null,
                showCheckmark: false,
                // Your own roster and one shared with you can have one name.
                avatar: roster.isOwned ? null : const Icon(Icons.link_rounded),
                label: Text(roster.name),
                selected: index == widget.selected,
                onSelected: (_) => widget.onSelected(index),
              ),
          ],
        ),
      ),
    );
  }
}
