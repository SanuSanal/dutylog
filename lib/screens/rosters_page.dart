import 'package:anjus_duties/config.dart';
import 'package:anjus_duties/models/roster.dart';
import 'package:anjus_duties/service/auth_service.dart';
import 'package:anjus_duties/service/duty_api.dart';
import 'package:anjus_duties/service/local_storage_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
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
      appBar: AppBar(
        title: const Text('Duty rosters'),
        actions: [
          if (_isSignedIn)
            TextButton(
              onPressed: _isBusy ? null : () => _run(signOut),
              child: const Text('Sign out'),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          _isSignedIn ? _buildCreateForm() : _buildSignIn(),
          const SizedBox(height: 16),
          if (_isBusy) const LinearProgressIndicator(),
          const SizedBox(height: 8),
          if (_rosters.isEmpty)
            const Center(
              child: Text(
                'No rosters yet',
                style: TextStyle(fontSize: 16, color: Colors.grey),
              ),
            ),
          for (final roster in _rosters) _buildRoster(roster),
          if (_isSignedIn) ...[
            const SizedBox(height: 24),
            Center(
              child: TextButton(
                style: TextButton.styleFrom(foregroundColor: Colors.red),
                onPressed: _isBusy ? null : _deleteAccount,
                child: const Text('Delete account'),
              ),
            ),
          ],
          Center(
            child: TextButton(
              onPressed: _openPrivacyPolicy,
              child: const Text('Privacy policy'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSignIn() {
    return Column(
      children: [
        const Text(
          'Sign in to create and share your own duties. To view someone '
          'else\'s, just open the link they sent you.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 16),
        ),
        const SizedBox(height: 16),
        ElevatedButton.icon(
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
      child: Column(
        children: [
          TextFormField(
            controller: _nameController,
            textCapitalization: TextCapitalization.words,
            maxLength: 8,
            decoration: InputDecoration(
              labelText: 'Name',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8.0),
              ),
              filled: true,
              fillColor: Colors.grey[200],
            ),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Please enter a name'
                : null,
          ),
          const SizedBox(height: 8),
          ElevatedButton(
            onPressed: _isBusy ? null : _create,
            child: const Text('Create roster'),
          ),
        ],
      ),
    );
  }

  Widget _buildRoster(Roster roster) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8.0),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.0)),
      child: ListTile(
        title: Text(
          roster.name,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(roster.isOwned ? 'Yours' : 'Shared with you'),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (roster.isOwned) ...[
              IconButton(
                tooltip: 'Share view-only link',
                icon: const Icon(Icons.share),
                onPressed: _isBusy ? null : () => _share(roster),
              ),
              IconButton(
                tooltip: 'Stop sharing',
                icon: const Icon(Icons.link_off),
                onPressed: _isBusy ? null : () => _stopSharing(roster),
              ),
            ],
            IconButton(
              tooltip: roster.isOwned ? 'Delete' : 'Remove',
              icon: const Icon(Icons.delete),
              onPressed: _isBusy ? null : () => _delete(roster),
            ),
          ],
        ),
      ),
    );
  }
}
