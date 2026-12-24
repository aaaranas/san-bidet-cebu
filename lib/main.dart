import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:google_fonts/google_fonts.dart';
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

  // The fonts ship in assets/google_fonts, so text looks right offline too.
  GoogleFonts.config.allowRuntimeFetching = false;
  LicenseRegistry.addLicense(() async* {
    for (final font in ['bricolagegrotesque', 'plusjakartasans']) {
      yield LicenseEntryWithLineBreaks(
        ['google_fonts'],
        await rootBundle.loadString('assets/google_fonts/OFL-$font.txt'),
      );
    }
    yield LicenseEntryWithLineBreaks(
      ['SanBidet font'],
      await rootBundle.loadString('assets/fonts/OFL-SanBidet.txt'),
    );
  });

  // Real paths instead of `/#/...`. Without this a shared `/bidet/<id>` link
  // opens the home screen.
  usePathUrlStrategy();

  // Flutter web hides its accessibility tree behind an "enable accessibility"
  // button that few people would find. Turn it on from the start.
  if (kIsWeb) SemanticsBinding.instance.ensureSemantics();

  final (_, prefs, _, _) = await (
    Supabase.initialize(
      url: AppConfig.supabaseUrl,
      anonKey: AppConfig.supabaseAnonKey,
    ),
    SharedPreferences.getInstance(),
    AppTheme.loadFonts(),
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
