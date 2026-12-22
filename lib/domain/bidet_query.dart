import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../data/models/bidet.dart';
import 'geo.dart';

enum BidetSort {
  nearest('Nearest'),
  topRated('Top rated'),
  newest('Newest');

  const BidetSort(this.label);
  final String label;
}

/// A bidet with its distance from the person looking, when that is known.
typedef Result = ({Bidet bidet, double? meters});

/// Everything the explore screen can be narrowed by. The list and the map
/// both draw from [apply], so they can never disagree.
@immutable
class BidetQuery {
  const BidetQuery({
    this.text = '',
    this.types = const {},
    this.openNow = false,
    this.freeOnly = false,
    this.publicOnly = false,
    this.stepFree = false,
    this.wellRated = false,
    this.sort = BidetSort.nearest,
  });

  final String text;
  final Set<BidetType> types;
  final bool openNow;
  final bool freeOnly;
  final bool publicOnly;
  final bool stepFree;
  final bool wellRated;
  final BidetSort sort;

  /// The order actually used: "nearest" means nothing until we know from where.
  BidetSort sortFor(LatLng? from) =>
      sort == BidetSort.nearest && from == null ? BidetSort.newest : sort;

  bool get isFiltering =>
      text.trim().isNotEmpty ||
      types.isNotEmpty ||
      openNow ||
      freeOnly ||
      publicOnly ||
      stepFree ||
      wellRated;

  BidetQuery copyWith({
    String? text,
    Set<BidetType>? types,
    bool? openNow,
    bool? freeOnly,
    bool? publicOnly,
    bool? stepFree,
    bool? wellRated,
    BidetSort? sort,
  }) =>
      BidetQuery(
        text: text ?? this.text,
        types: types ?? this.types,
        openNow: openNow ?? this.openNow,
        freeOnly: freeOnly ?? this.freeOnly,
        publicOnly: publicOnly ?? this.publicOnly,
        stepFree: stepFree ?? this.stepFree,
        wellRated: wellRated ?? this.wellRated,
        sort: sort ?? this.sort,
      );

  BidetQuery toggleType(BidetType t) => copyWith(
        types: types.contains(t) ? ({...types}..remove(t)) : {...types, t},
      );

  BidetQuery cleared() => BidetQuery(sort: sort);

  bool matches(Bidet b, DateTime now) {
    if (types.isNotEmpty && !types.contains(b.type)) return false;
    if (freeOnly && !b.isFree) return false;
    if (publicOnly && b.accessType != AccessType.public) return false;
    if (stepFree && !b.amenities.contains(Amenity.stepFree)) return false;
    if (wellRated && (!b.isRated || b.rating < 4)) return false;
    if (openNow) {
      final state = b.hours.stateAt(now);
      if (state != OpenState.open && state != OpenState.closingSoon) {
        return false;
      }
    }
    // Every word must appear somewhere, in any order: "sm spray" finds the
    // spray hose at SM City.
    final haystack =
        '${b.placeName} ${b.floor} ${b.type.label} ${b.accessType.label}'
            .toLowerCase();
    return text
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .every((word) => haystack.contains(word));
  }

  List<Result> apply(List<Bidet> all, {LatLng? from, required DateTime now}) {
    final results = <Result>[
      for (final b in all)
        if (matches(b, now))
          (bidet: b, meters: from == null ? null : Geo.metersBetween(from, b.point)),
    ];
    int newest(Result a, Result b) =>
        b.bidet.createdAt.compareTo(a.bidet.createdAt);

    results.sort((a, b) {
      final order = switch (sortFor(from)) {
        BidetSort.nearest => a.meters!.compareTo(b.meters!),
        BidetSort.topRated => b.bidet.rating.compareTo(a.bidet.rating),
        BidetSort.newest => 0,
      };
      return order != 0 ? order : newest(a, b);
    });
    return results;
  }
}

/// Where to send someone who needs one now: the closest that is not known to
/// be closed. Unknown hours still count, since most listings start without any.
Result? nearestUsable(List<Result> results, DateTime now) {
  final usable = results
      .where((r) =>
          r.meters != null && r.bidet.hours.stateAt(now) != OpenState.closed)
      .toList()
    ..sort((a, b) => a.meters!.compareTo(b.meters!));
  return usable.firstOrNull;
}
