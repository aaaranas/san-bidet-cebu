import 'package:flutter/foundation.dart';

enum OpenState { open, closingSoon, closed, unknown }

/// A daily schedule, in Cebu local time.
///
/// Free text ("mall hours") cannot answer "is it open right now?", which is
/// the question someone in a hurry is actually asking.
@immutable
class OpeningHours {
  const OpeningHours.unknown()
      : allDay = false,
        opens = null,
        closes = null;
  const OpeningHours.allDay()
      : allDay = true,
        opens = null,
        closes = null;
  const OpeningHours.daily(int this.opens, int this.closes) : allDay = false;

  final bool allDay;

  /// Minutes since midnight.
  final int? opens;
  final int? closes;

  bool get isKnown => allDay || opens != null;

  factory OpeningHours.fromMap(Map<String, dynamic> row) {
    if (row['open_24h'] == true) return const OpeningHours.allDay();
    final opens = _parse(row['opens_at']);
    final closes = _parse(row['closes_at']);
    if (opens == null || closes == null) return const OpeningHours.unknown();
    return OpeningHours.daily(opens, closes);
  }

  Map<String, dynamic> toMap() => {
        'open_24h': allDay,
        'opens_at': _format24(opens),
        'closes_at': _format24(closes),
      };

  /// Evaluated in Philippine time (UTC+8, no daylight saving) whatever the
  /// device is set to, because the building keeps Cebu time.
  OpenState stateAt(DateTime moment) {
    if (allDay) return OpenState.open;
    final from = opens, to = closes;
    if (from == null || to == null) return OpenState.unknown;

    final local = moment.toUtc().add(const Duration(hours: 8));
    final now = local.hour * 60 + local.minute;
    // `to <= from` means it stays open past midnight.
    final isOpen =
        to > from ? now >= from && now < to : now >= from || now < to;
    if (!isOpen) return OpenState.closed;

    final left = (to - now) % 1440;
    return left > 0 && left <= 30 ? OpenState.closingSoon : OpenState.open;
  }

  /// Short status for lists: "Open until 9 PM".
  String describe(DateTime moment) => switch (stateAt(moment)) {
        OpenState.unknown => 'Hours not listed',
        OpenState.closed => 'Closed · opens ${formatTime(opens!)}',
        OpenState.closingSoon => 'Closes soon · ${formatTime(closes!)}',
        OpenState.open =>
          allDay ? 'Open 24 hours' : 'Open until ${formatTime(closes!)}',
      };

  /// Full schedule: "9 AM – 9 PM daily".
  String? get schedule => allDay
      ? 'Open 24 hours'
      : opens == null
          ? null
          : '${formatTime(opens!)} – ${formatTime(closes!)} daily';

  static String formatTime(int minutes) {
    final h = minutes ~/ 60 % 24, m = minutes % 60;
    final h12 = h % 12 == 0 ? 12 : h % 12;
    final mm = m == 0 ? '' : ':${m.toString().padLeft(2, '0')}';
    return '$h12$mm ${h < 12 ? 'AM' : 'PM'}';
  }

  static int? _parse(Object? value) {
    final parts = value?.toString().split(':');
    if (parts == null || parts.length < 2) return null;
    final h = int.tryParse(parts[0]), m = int.tryParse(parts[1]);
    return h == null || m == null ? null : h * 60 + m;
  }

  static String? _format24(int? minutes) => minutes == null
      ? null
      : '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
          '${(minutes % 60).toString().padLeft(2, '0')}';

  @override
  bool operator ==(Object other) =>
      other is OpeningHours &&
      other.allDay == allDay &&
      other.opens == opens &&
      other.closes == closes;

  @override
  int get hashCode => Object.hash(allDay, opens, closes);
}
