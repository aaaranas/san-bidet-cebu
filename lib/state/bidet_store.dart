import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/bidet_repository.dart';
import '../data/models/bidet.dart';

enum StoreStatus {
  loading,

  /// Live data.
  ready,

  /// Showing the last copy saved on this device.
  offline,

  /// Nothing to show at all.
  failed,
}

/// The published bidets, held once for the whole app.
///
/// Keeps a copy on the device: a mall basement is exactly where someone needs
/// this and exactly where the signal is worst.
class BidetStore extends ChangeNotifier {
  BidetStore(this._repo, this._prefs) {
    _restore();
    _listen();
  }

  static const _cacheKey = 'bidets.v1';

  final BidetRepository _repo;
  final SharedPreferences _prefs;
  StreamSubscription<List<Bidet>>? _sub;

  List<Bidet> _bidets = const [];
  StoreStatus _status = StoreStatus.loading;
  bool _disposed = false;

  List<Bidet> get bidets => _bidets;
  StoreStatus get status => _status;

  Bidet? byId(String id) {
    for (final b in _bidets) {
      if (b.id == id) return b;
    }
    return null;
  }

  void _listen() {
    _sub?.cancel();
    _sub = _repo.watchApproved().listen(_accept, onError: (_) => refresh());
  }

  /// Fetches directly. Used for pull-to-refresh and when realtime drops.
  Future<void> refresh() async {
    try {
      _accept(await _repo.fetchApproved());
    } catch (_) {
      _set(_bidets.isEmpty ? StoreStatus.failed : StoreStatus.offline);
    }
  }

  Future<void> retry() {
    _set(StoreStatus.loading);
    _listen();
    return refresh();
  }

  void _accept(List<Bidet> bidets) {
    if (_disposed) return;
    final changed = !listEquals(bidets, _bidets);
    if (!changed && _status == StoreStatus.ready) return;
    _bidets = List.unmodifiable(bidets);
    _status = StoreStatus.ready;
    notifyListeners();
    if (changed) {
      _prefs.setString(
        _cacheKey,
        jsonEncode([for (final b in bidets) b.toRow()]),
      );
    }
  }

  void _set(StoreStatus status) {
    if (_disposed || _status == status) return;
    _status = status;
    notifyListeners();
  }

  void _restore() {
    final raw = _prefs.getString(_cacheKey);
    if (raw == null) return;
    try {
      _bidets = List.unmodifiable([
        for (final row in jsonDecode(raw) as List)
          Bidet.fromMap(row as Map<String, dynamic>),
      ]);
      if (_bidets.isNotEmpty) _status = StoreStatus.offline;
    } catch (_) {
      // An unreadable copy is worth no more than none.
      _prefs.remove(_cacheKey);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _sub?.cancel();
    super.dispose();
  }
}
