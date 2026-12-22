import 'package:flutter/foundation.dart' show kIsWeb;

/// Build-time configuration, supplied with `--dart-define`.
///
/// The defaults point at the current project so existing workflows keep
/// working. The publishable key is safe to ship in a client: it only grants
/// what the row level security policies allow.
abstract final class AppConfig {
  static const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://xwpmgvrvxqrvlmnxdvyp.supabase.co',
  );

  static const supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'sb_publishable_Hf0du3Xu6HrtpBwkUhdXqQ_xxVNKXlJ',
  );

  /// Sent to the tile servers. Must match the real application id: tile
  /// providers rate-limit by user agent.
  static const tileUserAgent = 'ph.sanbidet.cebu';

  /// Street map tiles. Override together to move to another provider.
  static const streetTiles = String.fromEnvironment(
    'STREET_TILES',
    defaultValue: 'https://server.arcgisonline.com/ArcGIS/rest/services/'
        'World_Street_Map/MapServer/tile/{z}/{y}/{x}',
  );
  static const streetAttribution = String.fromEnvironment(
    'STREET_ATTRIBUTION',
    defaultValue: '© Esri, © OpenStreetMap contributors',
  );

  static const _webOrigin = String.fromEnvironment('WEB_ORIGIN');

  /// Public origin of the web app, used for shared links and password resets.
  /// The web build knows its own address; the mobile builds have to be told.
  static String get webOrigin => _webOrigin.isNotEmpty
      ? _webOrigin
      : kIsWeb
          ? Uri.base.origin
          : 'https://san-bidet-cebu-admin.vercel.app';

  static const storageBucket = 'bidet-images';

  /// Matches `file_size_limit` on the bucket (migration 0004).
  static const maxPhotoBytes = 5 * 1024 * 1024;
}
