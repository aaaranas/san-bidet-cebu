import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../features/map/map_style.dart';

/// The chosen map background and overlay, remembered on the device.
class MapPrefs extends ChangeNotifier {
  MapPrefs(this._prefs)
      : _style = MapStyle.values.asNameMap()[_prefs.getString(_styleKey)] ??
            MapStyle.streets,
        _walkRange = _prefs.getBool(_rangeKey) ?? false;

  static const _styleKey = 'map.style';
  static const _rangeKey = 'map.walkRange';

  final SharedPreferences _prefs;
  MapStyle _style;
  bool _walkRange;

  MapStyle get style => _style;
  bool get walkRange => _walkRange;

  set style(MapStyle value) {
    _style = value;
    _prefs.setString(_styleKey, value.name);
    notifyListeners();
  }

  set walkRange(bool value) {
    _walkRange = value;
    _prefs.setBool(_rangeKey, value);
    notifyListeners();
  }
}
