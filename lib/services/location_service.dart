import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

/// Why a location request failed, so the message can say what to do about it.
enum LocationError {
  serviceDisabled('Location is turned off on this device. Turn it on and try '
      'again.'),
  denied('Allow location access to see what is closest to you.'),
  blocked('Location is blocked for this app. You can allow it in your device '
      'or browser settings.'),
  failed('Could not find your location. Try again in a moment.');

  const LocationError(this.message);
  final String message;
}

typedef LocationResult = ({LatLng? point, LocationError? error});

class LocationService {
  const LocationService();

  /// True when a fix can be had without showing a permission prompt.
  Future<bool> isGranted() async {
    try {
      final p = await Geolocator.checkPermission();
      return p == LocationPermission.always || p == LocationPermission.whileInUse;
    } catch (_) {
      return false;
    }
  }

  Future<LocationResult> locate() async {
    LocationResult fail(LocationError e) => (point: null, error: e);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return fail(LocationError.serviceDisabled);
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        return fail(LocationError.denied);
      }
      if (permission == LocationPermission.deniedForever) {
        return fail(LocationError.blocked);
      }
      final p = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 15),
      );
      return (point: LatLng(p.latitude, p.longitude), error: null);
    } catch (_) {
      return fail(LocationError.failed);
    }
  }
}
