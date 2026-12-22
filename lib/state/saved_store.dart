import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Bookmarked bidets. Kept on the device so it works without an account.
class SavedStore extends ChangeNotifier {
  SavedStore(this._prefs) : _ids = {...?_prefs.getStringList(_key)};

  static const _key = 'saved.v1';

  final SharedPreferences _prefs;
  final Set<String> _ids;

  Set<String> get ids => Set.unmodifiable(_ids);
  bool contains(String id) => _ids.contains(id);

  /// Returns true when the bidet is now saved.
  bool toggle(String id) {
    final added = _ids.add(id);
    if (!added) _ids.remove(id);
    _prefs.setStringList(_key, _ids.toList());
    notifyListeners();
    return added;
  }
}
