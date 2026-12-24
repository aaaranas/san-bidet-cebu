import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import 'opening_hours.dart';

export 'opening_hours.dart';

enum BidetType {
  sprayHose('spray_hose', 'Spray hose', 'Handheld sprayer beside the toilet'),
  bidetSeat('bidet_seat', 'Bidet seat', 'Built into the seat or bowl'),
  tabo('tabo', 'Tabo', 'Water with a dipper');

  const BidetType(this.id, this.label, this.hint);

  final String id;
  final String label;
  final String hint;

  static BidetType fromId(String? id) =>
      values.firstWhere((t) => t.id == id, orElse: () => sprayHose);
}

/// Who can actually walk in.
enum AccessType {
  public('public', 'Open to anyone'),
  customer('customer', 'Customers only'),
  staff('staff', 'Ask staff first');

  const AccessType(this.id, this.label);

  final String id;
  final String label;

  static AccessType fromId(String? id) =>
      values.firstWhere((a) => a.id == id, orElse: () => public);
}

/// Ids must match the `bidets_amenities_known` constraint (migration 0004).
enum Amenity {
  stepFree('step_free', 'Step-free access'),
  soap('soap', 'Soap'),
  tissue('tissue', 'Tissue'),
  lock('lock', 'Door locks'),
  babyChange('baby_change', 'Baby changing'),
  shower('shower', 'Shower');

  const Amenity(this.id, this.label);

  final String id;
  final String label;
}

enum BidetStatus {
  pending('pending'),
  approved('approved'),
  rejected('rejected');

  const BidetStatus(this.id);

  final String id;

  static BidetStatus fromId(String? id) =>
      values.firstWhere((s) => s.id == id, orElse: () => pending);
}

/// A single mapped bidet. Compared by value, so an unchanged realtime snapshot
/// does not rebuild the map.
@immutable
class Bidet {
  const Bidet({
    required this.id,
    required this.placeName,
    required this.floor,
    required this.type,
    required this.latitude,
    required this.longitude,
    required this.createdAt,
    this.status = BidetStatus.pending,
    this.rating = 0,
    this.ratingCount = 0,
    this.cleanlinessRating = 0,
    this.pressureRating = 0,
    this.accessibilityRating = 0,
    this.privacyRating = 0,
    this.imageUrl,
    this.accessType = AccessType.public,
    this.hours = const OpeningHours.unknown(),
    this.hoursNote,
    this.feeNote,
    this.amenities = const {},
    this.confirmCount = 0,
    this.lastConfirmedAt,
    this.rejectionReason,
    this.submittedBy,
    this.submittedByUsername,
  });

  final String id;
  final String placeName;

  /// Where it is inside the building.
  final String floor;
  final BidetType type;
  final double latitude;
  final double longitude;
  final DateTime createdAt;
  final BidetStatus status;

  final double rating;
  final int ratingCount;
  final double cleanlinessRating;
  final double pressureRating;
  final double accessibilityRating;
  final double privacyRating;

  final String? imageUrl;
  final AccessType accessType;
  final OpeningHours hours;
  final String? hoursNote;
  final String? feeNote;
  final Set<Amenity> amenities;

  /// How many people have said it is still there, and when one last did.
  final int confirmCount;
  final DateTime? lastConfirmedAt;

  /// Why a moderator turned it down, shown to the contributor.
  final String? rejectionReason;
  final String? submittedBy;
  final String? submittedByUsername;

  LatLng get point => LatLng(latitude, longitude);
  bool get isRated => ratingCount > 0;

  bool get isFree {
    final fee = feeNote?.trim().toLowerCase() ?? '';
    return const {'', 'free', 'none', 'no', '0', 'n/a'}.contains(fee);
  }

  String get feeLabel => isFree ? 'Free' : feeNote!.trim();

  factory Bidet.fromMap(Map<String, dynamic> row) {
    double number(String key) => (row[key] as num?)?.toDouble() ?? 0;
    final amenityIds = (row['amenities'] as List?)?.toSet() ?? const {};

    return Bidet(
      id: row['id']?.toString() ?? '',
      placeName: row['place_name'] as String? ?? '',
      floor: row['floor'] as String? ?? '',
      type: BidetType.fromId(row['type'] as String?),
      latitude: number('latitude'),
      longitude: number('longitude'),
      createdAt: DateTime.tryParse(row['created_at']?.toString() ?? '') ??
          DateTime.now(),
      status: BidetStatus.fromId(row['status'] as String?),
      rating: number('rating'),
      ratingCount: (row['rating_count'] as num?)?.toInt() ?? 0,
      cleanlinessRating: number('cleanliness_rating'),
      pressureRating: number('pressure_rating'),
      accessibilityRating: number('accessibility_rating'),
      privacyRating: number('privacy_rating'),
      imageUrl: row['image_url'] as String?,
      accessType: AccessType.fromId(row['access_type'] as String?),
      hours: OpeningHours.fromMap(row),
      hoursNote: row['hours_note'] as String?,
      feeNote: row['fee_note'] as String?,
      amenities: {
        for (final a in Amenity.values)
          if (amenityIds.contains(a.id)) a,
      },
      confirmCount: (row['confirm_count'] as num?)?.toInt() ?? 0,
      lastConfirmedAt:
          DateTime.tryParse(row['last_confirmed_at']?.toString() ?? ''),
      rejectionReason: row['rejection_reason'] as String?,
      submittedBy: row['submitted_by'] as String?,
      // PostgREST nests the related profile when the query asks for it.
      submittedByUsername: switch (row['profiles']) {
        {'username': final String u} => u,
        _ => null,
      },
    );
  }

  /// The columns a person may edit. Nulls are included so that clearing a
  /// field on an existing listing really clears it.
  Map<String, dynamic> toDetails() => {
        'place_name': placeName,
        'floor': floor,
        'type': type.id,
        'latitude': latitude,
        'longitude': longitude,
        'access_type': accessType.id,
        ...hours.toMap(),
        'hours_note': _orNull(hoursNote),
        'fee_note': _orNull(feeNote),
        'amenities': [for (final a in amenities) a.id],
        'image_url': imageUrl,
      };

  /// Insert payload. Columns the server owns (ratings, timestamps) are left
  /// out; the database ignores them from contributors anyway.
  Map<String, dynamic> toInsert({required String userId}) => {
        ...toDetails()
          ..removeWhere((_, v) => v == null || v == false || v is List && v.isEmpty),
        'status': BidetStatus.pending.id,
        'submitted_by': userId,
      };

  /// Full row in the server's own shape, for the offline copy.
  Map<String, dynamic> toRow() => {
        ...toDetails(),
        'id': id,
        'created_at': createdAt.toIso8601String(),
        'status': status.id,
        'rating': rating,
        'rating_count': ratingCount,
        'cleanliness_rating': cleanlinessRating,
        'pressure_rating': pressureRating,
        'accessibility_rating': accessibilityRating,
        'privacy_rating': privacyRating,
        'confirm_count': confirmCount,
        'last_confirmed_at': lastConfirmedAt?.toIso8601String(),
      };

  static String? _orNull(String? s) =>
      s == null || s.trim().isEmpty ? null : s.trim();

  Bidet copyWith({
    String? id,
    BidetStatus? status,
    String? imageUrl,
    String? rejectionReason,
  }) =>
      Bidet(
        id: id ?? this.id,
        placeName: placeName,
        floor: floor,
        type: type,
        latitude: latitude,
        longitude: longitude,
        createdAt: createdAt,
        status: status ?? this.status,
        rating: rating,
        ratingCount: ratingCount,
        cleanlinessRating: cleanlinessRating,
        pressureRating: pressureRating,
        accessibilityRating: accessibilityRating,
        privacyRating: privacyRating,
        imageUrl: imageUrl ?? this.imageUrl,
        accessType: accessType,
        hours: hours,
        hoursNote: hoursNote,
        feeNote: feeNote,
        amenities: amenities,
        confirmCount: confirmCount,
        lastConfirmedAt: lastConfirmedAt,
        rejectionReason: rejectionReason ?? this.rejectionReason,
        submittedBy: submittedBy,
        submittedByUsername: submittedByUsername,
      );

  List<Object?> get _props => [
        id, placeName, floor, type, latitude, longitude, createdAt, status, //
        rating, ratingCount, cleanlinessRating, pressureRating,
        accessibilityRating, privacyRating, imageUrl, accessType, hours,
        hoursNote, feeNote, confirmCount, lastConfirmedAt, rejectionReason,
        submittedBy, submittedByUsername,
      ];

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Bidet &&
          listEquals(other._props, _props) &&
          setEquals(other.amenities, amenities);

  @override
  int get hashCode =>
      Object.hash(Object.hashAll(_props), Object.hashAllUnordered(amenities));
}

/// One person's scores for a bidet, before averaging.
@immutable
class BidetRating {
  const BidetRating({
    required this.cleanliness,
    required this.pressure,
    required this.accessibility,
    required this.privacy,
    this.comment = '',
    this.commentStatus = BidetStatus.pending,
  });

  final double cleanliness;
  final double pressure;
  final double accessibility;
  final double privacy;

  /// What they wrote, or empty. Public only once a moderator approves it.
  final String comment;
  final BidetStatus commentStatus;

  double get overall => (cleanliness + pressure + accessibility + privacy) / 4;

  factory BidetRating.fromMap(Map<String, dynamic> row) {
    double v(String k) => (row[k] as num?)?.toDouble() ?? 0;
    return BidetRating(
      cleanliness: v('cleanliness'),
      pressure: v('pressure'),
      accessibility: v('accessibility'),
      privacy: v('privacy'),
      comment: row['comment'] as String? ?? '',
      commentStatus: BidetStatus.fromId(row['comment_status'] as String?),
    );
  }
}

/// Someone's comment on a bidet, with the scores they gave it.
@immutable
class Review {
  const Review({
    required this.id,
    required this.bidetId,
    required this.placeName,
    required this.rating,
    required this.createdAt,
    this.author = 'Someone',
    this.helpfulCount = 0,
    this.helpfulByMe = false,
    this.isMine = false,
  });

  final String id;
  final String bidetId;
  final String placeName;
  final String author;
  final BidetRating rating;
  final DateTime createdAt;
  final int helpfulCount;
  final bool helpfulByMe;
  final bool isMine;

  String get comment => rating.comment;

  Review withHelpful(bool on) => on == helpfulByMe
      ? this
      : Review(
          id: id,
          bidetId: bidetId,
          placeName: placeName,
          author: author,
          rating: rating,
          createdAt: createdAt,
          isMine: isMine,
          helpfulByMe: on,
          helpfulCount: helpfulCount + (on ? 1 : -1),
        );

  factory Review.fromMap(Map<String, dynamic> row) => Review(
        id: row['id'].toString(),
        bidetId: row['bidet_id'].toString(),
        placeName: row['place_name'] as String? ?? '',
        author: row['username'] as String? ?? 'Someone',
        rating: BidetRating.fromMap(row),
        createdAt: DateTime.tryParse(row['commented_at']?.toString() ?? '') ??
            DateTime.now(),
        helpfulCount: (row['helpful_count'] as num?)?.toInt() ?? 0,
        helpfulByMe: row['helpful_by_me'] == true,
        isMine: row['is_mine'] == true,
      );
}

typedef Contributor = ({String name, int bidets, int reviews});

/// How the map corrects itself: the app catalogues physical things that close
/// and break.
enum ReportKind {
  gone('gone', 'It is gone', 'The bidet or restroom no longer exists'),
  broken('broken', 'It is broken', 'There, but not usable right now'),
  inaccurate('inaccurate', 'Details are wrong', 'Wrong floor, type or name'),
  duplicate('duplicate', 'Already listed', 'The same bidet appears twice'),
  other('other', 'Something else', 'Tell us what is off');

  const ReportKind(this.id, this.label, this.hint);

  final String id;
  final String label;
  final String hint;

  static ReportKind fromId(String? id) =>
      values.firstWhere((r) => r.id == id, orElse: () => other);
}

@immutable
class BidetReport {
  const BidetReport({
    required this.id,
    required this.bidetId,
    required this.kind,
    required this.createdAt,
    this.note,
    this.reporter,
  });

  final String id;
  final String bidetId;
  final ReportKind kind;
  final DateTime createdAt;
  final String? note;
  final String? reporter;

  factory BidetReport.fromMap(Map<String, dynamic> row) => BidetReport(
        id: row['id'].toString(),
        bidetId: row['bidet_id'].toString(),
        kind: ReportKind.fromId(row['kind'] as String?),
        createdAt: DateTime.tryParse(row['created_at']?.toString() ?? '') ??
            DateTime.now(),
        note: row['note'] as String?,
        reporter: switch (row['profiles']) {
          {'username': final String u} => u,
          _ => null,
        },
      );
}

/// A possible duplicate near a proposed location.
@immutable
class NearbyBidet {
  const NearbyBidet({
    required this.id,
    required this.placeName,
    required this.floor,
    required this.distanceMeters,
    this.isPending = false,
  });

  final String id;
  final String placeName;
  final String floor;
  final double distanceMeters;
  final bool isPending;

  factory NearbyBidet.fromMap(Map<String, dynamic> row) => NearbyBidet(
        id: row['id']?.toString() ?? '',
        placeName: row['place_name'] as String? ?? '',
        floor: row['floor'] as String? ?? '',
        distanceMeters: (row['distance_m'] as num?)?.toDouble() ?? 0,
        isPending: row['status'] == BidetStatus.pending.id,
      );
}
