import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Runs before every test file. Loads the real fonts, so text measures as it
/// does in the app.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final (family, prefix) in [
    ('Funnel Display', 'FunnelDisplay-'),
    ('Funnel Sans', 'FunnelSans-'),
    ('SanBidet', 'SanBidet-'),
  ]) {
    final loader = FontLoader(family);
    for (final file in Directory('assets/fonts').listSync().whereType<File>()) {
      if (!file.uri.pathSegments.last.startsWith(prefix)) continue;
      loader.addFont(
          file.readAsBytes().then((b) => ByteData.sublistView(b)));
    }
    await loader.load();
  }
  await testMain();
}
