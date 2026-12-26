import 'dart:io';

import 'package:anjus_duties/config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the site address and client ID are the same everywhere', () {
    for (final (file, text) in [
      (
        'android/app/src/main/AndroidManifest.xml',
        'android:host="${Uri.parse(siteUrl).host}"'
      ),
      ('worker/wrangler.jsonc', '"$googleServerClientId"'),
      ('site/delete-account.html', '"$googleServerClientId"'),
      ('site/index.html', '$siteUrl/preview.png'),
      ('store/listing.md', '$siteUrl/privacy'),
      ('store/listing.md', '$siteUrl/delete-account'),
    ]) {
      expect(File(file).readAsStringSync(), contains(text), reason: file);
    }
  });
}
