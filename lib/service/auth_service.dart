import 'package:anjus_duties/config.dart';
import 'package:anjus_duties/models/roster.dart';
import 'package:anjus_duties/service/duty_api.dart';
import 'package:anjus_duties/service/local_storage_service.dart';
import 'package:google_sign_in/google_sign_in.dart';

Future<void>? _initialized;

Future<GoogleSignIn> _google() async {
  await (_initialized ??=
      GoogleSignIn.instance.initialize(serverClientId: googleServerClientId));
  return GoogleSignIn.instance;
}

/// Returns false if the user closed the Google account picker.
Future<bool> signInWithGoogle() async {
  final String? idToken;
  try {
    final account = await (await _google()).authenticate();
    idToken = account.authentication.idToken;
  } on GoogleSignInException catch (e) {
    if (e.code == GoogleSignInExceptionCode.canceled) return false;
    throw ApiException('Google sign-in failed (${e.code.name}).');
  }
  if (idToken == null) throw const ApiException('Google sign-in failed.');
  await DutyApi.instance.signIn(idToken);
  return true;
}

/// Signs out here even if the server cannot be reached.
Future<void> signOut() async {
  try {
    await DutyApi.instance.signOut();
  } on ApiException {
    // The session expires on its own.
  }
  await _forgetAccount();
  await (await _google()).signOut();
}

/// Deletes the account everywhere. Nothing changes here if the server fails.
Future<void> deleteAccount() async {
  await DutyApi.instance.deleteAccount();
  await _forgetAccount();
  try {
    await (await _google()).disconnect();
  } on Exception {
    // The account is gone; only Google's record of the permission remains.
  }
}

/// Keeps rosters that others shared, which need no account.
Future<void> _forgetAccount() async {
  await clearSessionToken();
  await saveRosters(mergeOwnedRosters(await loadRosters(), const []));
}

/// Refreshes the saved copy of the user's own rosters.
Future<void> syncOwnedRosters() async {
  final fromServer = await DutyApi.instance.fetchOwnedRosters();
  await saveRosters(mergeOwnedRosters(await loadRosters(), fromServer));
}
