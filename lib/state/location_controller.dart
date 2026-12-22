import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../services/location_service.dart';

/// Where the user is, shared by every screen that shows a distance.
class LocationController extends ChangeNotifier {
  LocationController(this._service) {
    _resume();
  }

  final LocationService _service;
  LatLng? _point;
  LocationError? _error;
  bool _busy = false;
  bool _disposed = false;

  LatLng? get point => _point;
  LocationError? get error => _error;
  bool get isBusy => _busy;

  /// Only looks up the position unasked when that needs no permission prompt.
  /// A prompt before the app has explained itself mostly gets refused.
  Future<void> _resume() async {
    if (await _service.isGranted()) await locate();
  }

  /// Asks for permission if needed. Returns the position, or null with
  /// [error] set.
  Future<LatLng?> locate() async {
    if (_disposed) return null;
    _busy = true;
    notifyListeners();
    final result = await _service.locate();
    if (_disposed) return null;
    _busy = false;
    _error = result.error;
    // Keep the last good fix when a refresh fails.
    _point = result.point ?? _point;
    notifyListeners();
    return result.point;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
