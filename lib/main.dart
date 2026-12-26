import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/app_config.dart';
import 'core/ui.dart';
import 'data/auth_repository.dart';
import 'data/bidet_repository.dart';
import 'widgets/water.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(
      ['Funnel Display', 'Funnel Sans'],
      await rootBundle.loadString('assets/fonts/OFL-Funnel.txt'),
    );
    yield LicenseEntryWithLineBreaks(
      ['Young Serif'],
      await rootBundle.loadString('assets/fonts/OFL-YoungSerif.txt'),
    );
  });

  // Real paths instead of `/#/...`. Without this a shared `/bidet/<id>` link
  // opens the home screen.
  usePathUrlStrategy();

  // Flutter web hides its accessibility tree behind an "enable accessibility"
  // button that few people would find. Turn it on from the start.
  if (kIsWeb) SemanticsBinding.instance.ensureSemantics();

  final (_, prefs, _) = await (
    Supabase.initialize(
      url: AppConfig.supabaseUrl,
      anonKey: AppConfig.supabaseAnonKey,
    ),
    SharedPreferences.getInstance(),
    Water.load(),
  ).wait;
  final client = Supabase.instance.client;

  runApp(
    SanBidetApp(
      repo: SupabaseBidetRepository(client),
      auth: SupabaseAuthRepository(client),
      prefs: prefs,
    ),
  );
}
