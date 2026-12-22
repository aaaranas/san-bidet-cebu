import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_config.dart';
import '../data/models/bidet.dart';

/// Handing a bidet off to the rest of the device.
class PlaceActions {
  const PlaceActions();

  /// Also an Android App Link, so it opens the app where installed.
  String shareUrl(Bidet bidet) => '${AppConfig.webOrigin}/bidet/${bidet.id}';

  /// The cross-platform Google Maps URL: unlike `geo:` it also works on iOS
  /// and in a desktop browser.
  Uri directionsUri(Bidet bidet) => Uri.https('www.google.com', '/maps/dir/', {
        'api': '1',
        'destination': '${bidet.latitude},${bidet.longitude}',
        'travelmode': 'walking',
      });

  Future<bool> openDirections(Bidet bidet) async {
    try {
      return await launchUrl(
        directionsUri(bidet),
        mode: kIsWeb
            ? LaunchMode.platformDefault
            : LaunchMode.externalApplication,
      );
    } catch (_) {
      return false;
    }
  }

  /// Opens the share sheet, or copies the link on web, where a share sheet is
  /// often missing. Returns true when the link was copied.
  Future<bool> share(Bidet bidet) async {
    if (kIsWeb) {
      await Clipboard.setData(ClipboardData(text: shareUrl(bidet)));
      return true;
    }
    final where = bidet.floor.trim().isEmpty
        ? bidet.placeName
        : '${bidet.placeName}, ${bidet.floor}';
    await Share.share(
      '$where\n${shareUrl(bidet)}',
      subject: '${bidet.placeName} on SanBidet Cebu',
    );
    return false;
  }
}
