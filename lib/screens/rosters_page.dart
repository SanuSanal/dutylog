import 'package:anjus_duties/config.dart';
import 'package:anjus_duties/models/roster.dart';
import 'package:anjus_duties/service/auth_service.dart';
import 'package:anjus_duties/service/duty_api.dart';
import 'package:anjus_duties/service/local_storage_service.dart';
import 'package:anjus_duties/service/share_service.dart';
import 'package:anjus_duties/widget/nickname_dialog.dart';
import 'package:anjus_duties/widget/top_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

class RostersPage extends StatefulWidget {
  const RostersPage({super.key});

  @override
  RostersPageState createState() => RostersPageState();
}

class RostersPageState extends State<RostersPage> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  List<Roster> _rosters = [];
  bool _isSignedIn = false;
  bool _isBusy = false;
  String _appVersion = '';

  @override
  void initState() {
    super.initState();
    _reload();
    _loadAppVersion();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _loadAppVersion() async {
    final info = await PackageInfo.fromPlatform();
    if (mounted) setState(() => _appVersion = info.version);
  }

  Future<void> _reload() async {
    final rosters = await loadRosters();
    final isSignedIn = await loadSessionToken() != null;
    if (!mounted) return;
    setState(() {
      _rosters = rosters;
      _isSignedIn = isSignedIn;
    });
  }

  /// Runs [action] with the buttons disabled, then shows any error.
  Future<void> _run(Future<void> Function() action) async {
    setState(() => _isBusy = true);
    try {
      await action();
    } on ApiException catch (e) {
      _showMessage(e.message);
    } finally {
      await _reload();
      if (mounted) setState(() => _isBusy = false);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _signIn() => _run(() async {
        if (await signInWithGoogle()) await syncOwnedRosters();
      });

  Future<void> _create() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    await _run(() async {
      await DutyApi.instance.createRoster(_nameController.text.trim());
      _nameController.clear();
      await syncOwnedRosters();
    });
  }

  Future<void> _share(Roster roster) => _run(() async {
        final link = await DutyApi.instance.createShareLink(roster);
        await Share.share(
            "Hi,\n\nI'm sharing ${roster.name}'s duty calendar with you.\n\nClick the link to view: $link");
      });

  Future<void> _stopSharing(Roster roster) async {
    if (!await _confirm('Stop sharing?',
        'Every link to ${roster.name}\'s duties will stop working.', 'Stop')) {
      return;
    }
    await _run(() async {
      await DutyApi.instance.revokeShareLinks(roster);
      _showMessage('Sharing stopped.');
    });
  }

  Future<void> _rename(Roster roster) async {
    final nickname = await askNickname(context, roster);
    if (nickname != null) await _run(() => saveNickname(roster, nickname));
  }

  Future<void> _delete(Roster roster) async {
    if (roster.isOwned) {
      if (!await _confirm(
          'Delete ${roster.name}?',
          'All duties in it will be deleted for everyone. This cannot be undone.',
          'Delete')) {
        return;
      }
      await _run(() async {
        await DutyApi.instance.deleteRoster(roster);
        await syncOwnedRosters();
      });
    } else {
      await _run(() async => saveRosters([
            for (final saved in await loadRosters())
              if (!saved.isSameAs(roster)) saved
          ]));
    }
  }

  Future<void> _deleteAccount() async {
    if (!await _confirm(
        'Delete your account?',
        'Your account, your rosters and all their duties will be deleted, and '
            'links you shared will stop working. This cannot be undone.',
        'Delete account')) {
      return;
    }
    await _run(() async {
      await deleteAccount();
      _showMessage('Account deleted.');
    });
  }

  Future<void> _openPrivacyPolicy() async {
    var opened = false;
    try {
      opened = await launchUrl(Uri.parse(privacyPolicyUrl),
          mode: LaunchMode.externalApplication);
    } on PlatformException {
      // Reported below.
    }
    if (!opened) _showMessage('Could not open $privacyPolicyUrl');
  }

  Future<bool> _confirm(String title, String message, String action) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            // Everything confirmed here is hard or impossible to undo.
            style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error),
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: TopBar(
        title: 'Duty rosters',
        actions: [
          if (_isSignedIn)
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: Colors.white,
                disabledForegroundColor: Colors.white54,
                backgroundColor: Colors.white12,
                minimumSize: const Size(48, 40),
              ),
              onPressed: _isBusy ? null : () => _run(signOut),
              child: const Text('Sign out'),
            ),
        ],
      ),
      body: Column(
        children: [
          // Keeps its height, so nothing jumps when it appears.
          SizedBox(
              height: 4,
              child: _isBusy ? const LinearProgressIndicator() : null),
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                  16, 12, 16, 16 + MediaQuery.paddingOf(context).bottom),
              children: [
                _isSignedIn ? _buildCreateForm() : _buildSignIn(),
                ..._buildSection(
                    'Your rosters', _rosters.where((roster) => roster.isOwned)),
                ..._buildSection('Shared with you',
                    _rosters.where((roster) => !roster.isOwned)),
                const SizedBox(height: 32),
                _buildFooter(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPanel({required List<Widget> children}) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }

  Widget _buildSignIn() {
    final text = Theme.of(context).textTheme;
    return _buildPanel(
      children: [
        Text('Make your own roster', style: text.headlineSmall),
        const SizedBox(height: 8),
        Text(
          'Sign in to add your duties and share them. To see someone else\'s, '
          'just open the link they sent you.',
          style: text.bodyLarge,
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: _isBusy ? null : _signIn,
          icon: const Icon(Icons.login_rounded),
          label: const Text('Sign in with Google'),
        ),
      ],
    );
  }

  Widget _buildCreateForm() {
    return Form(
      key: _formKey,
      child: _buildPanel(
        children: [
          Text('New roster', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          TextFormField(
            controller: _nameController,
            textCapitalization: TextCapitalization.words,
            maxLength: 8,
            decoration: InputDecoration(
              labelText: 'Name',
              fillColor: Theme.of(context).colorScheme.surface,
            ),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Please enter a name'
                : null,
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: _isBusy ? null : _create,
            child: const Text('Create roster'),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildSection(String title, Iterable<Roster> rosters) {
    if (rosters.isEmpty) return const [];
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 28, 4, 4),
        child: Text(title, style: Theme.of(context).textTheme.titleLarge),
      ),
      for (final roster in rosters) _buildRoster(roster),
    ];
  }

  Widget _buildRoster(Roster roster) {
    final colors = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: CircleAvatar(
        backgroundColor: colors.primaryContainer,
        foregroundColor: colors.onPrimaryContainer,
        child: Text(roster.displayName.characters.first.toUpperCase()),
      ),
      title: Text(roster.displayName,
          style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle:
          roster.nickname == null ? null : Text('Shared as ${roster.name}'),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (roster.isOwned) ...[
            IconButton(
              tooltip: 'Share view-only link',
              icon: const Icon(Icons.share_rounded),
              onPressed: _isBusy ? null : () => _share(roster),
            ),
            PopupMenuButton<void Function()>(
              tooltip: 'More for ${roster.name}',
              enabled: !_isBusy,
              onSelected: (action) => action(),
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: () => _stopSharing(roster),
                  child: const ListTile(
                    leading: Icon(Icons.link_off_rounded),
                    title: Text('Stop sharing'),
                  ),
                ),
                PopupMenuItem(
                  value: () => _delete(roster),
                  child: ListTile(
                    iconColor: colors.error,
                    textColor: colors.error,
                    leading: const Icon(Icons.delete_outline_rounded),
                    title: const Text('Delete roster'),
                  ),
                ),
              ],
            ),
          ] else ...[
            IconButton(
              tooltip: 'Rename',
              icon: const Icon(Icons.edit_outlined),
              onPressed: _isBusy ? null : () => _rename(roster),
            ),
            IconButton(
              tooltip: 'Remove',
              icon: const Icon(Icons.close_rounded),
              onPressed: _isBusy ? null : () => _delete(roster),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFooter() {
    final theme = Theme.of(context);
    return Column(
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          children: [
            TextButton(
              onPressed: _openPrivacyPolicy,
              child: const Text('Privacy policy'),
            ),
            if (_isSignedIn)
              TextButton(
                style: TextButton.styleFrom(
                    foregroundColor: theme.colorScheme.error),
                onPressed: _isBusy ? null : _deleteAccount,
                child: const Text('Delete account'),
              ),
          ],
        ),
        if (_appVersion.isNotEmpty)
          Text(
            'DutyLog $_appVersion',
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
      ],
    );
  }
}
