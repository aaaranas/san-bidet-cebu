import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/app_config.dart';
import 'models/bidet.dart';

/// A failure whose message is fit to show as it is.
class BidetFailure implements Exception {
  const BidetFailure(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Everything the app can do with bidet records. Screens depend on this rather
/// than on Supabase, which is what makes them testable (see `test/fakes.dart`).
abstract interface class BidetRepository {
  /// Live approved bidets.
  Stream<List<Bidet>> watchApproved();
  Future<List<Bidet>> fetchApproved();
  Future<Bidet> fetchById(String id);

  // Contributing ------------------------------------------------------------
  /// Everything this user submitted, in any state.
  Future<List<Bidet>> fetchMine(String userId);
  Future<List<NearbyBidet>> findNearby(double latitude, double longitude);

  /// Stores a photo and returns its public URL. Done before the row is written,
  /// because contributors may not edit a listing once it is published.
  Future<String> uploadPhoto(Uint8List bytes, String fileName);
  Future<Bidet> add(Bidet bidet, {required String? userId});

  /// Saves edited details. From a contributor this also puts the listing back
  /// in the review queue; the database enforces that.
  Future<Bidet> update(Bidet bidet);
  Future<void> delete(String id);

  // Community ---------------------------------------------------------------
  Future<BidetRating?> fetchMyRating(String bidetId);
  Future<Set<String>> fetchRatedIds();
  Future<void> rate(String bidetId, BidetRating rating);

  /// Approved comments, newest first: for one bidet, or across all of them.
  Future<List<Review>> fetchReviews({String? bidetId});
  Future<void> setHelpful(String reviewId, bool helpful);
  Future<List<Contributor>> fetchTopContributors();

  /// Records that this user found it there and working.
  Future<void> confirm(String bidetId);
  Future<void> report(String bidetId, ReportKind kind, String? note);

  // Moderation --------------------------------------------------------------
  Future<List<Bidet>> fetchAll();
  Future<List<Bidet>> fetchPending();
  Future<void> approve(String id);
  Future<void> reject(String id, String reason);
  Future<List<BidetReport>> fetchOpenReports();

  /// Comments waiting for a decision.
  Future<List<Review>> fetchPendingReviews();

  /// Takes the whole review, so that only the words that were read are judged.
  Future<void> moderateReview(Review review, {required bool approve});

  /// Closes every open report about a listing.
  Future<void> resolveReports(String bidetId);
}

class SupabaseBidetRepository implements BidetRepository {
  SupabaseBidetRepository(this._db);

  final SupabaseClient _db;

  static const _table = 'bidets';

  /// Embeds the contributor's username (foreign key from migration 0003).
  static const _withProfile =
      '*, profiles!bidets_submitted_by_profile_fkey(username)';

  @override
  Stream<List<Bidet>> watchApproved() => _db
      .from(_table)
      .stream(primaryKey: ['id'])
      .order('created_at')
      // Admins and authors can also see unpublished rows, so filter here.
      .map((rows) => [
            for (final row in rows)
              if (row['status'] == BidetStatus.approved.id) Bidet.fromMap(row),
          ]);

  Future<List<Bidet>> _fetch({
    String? column,
    Object? equals,
    bool ascending = false,
  }) =>
      _guard(() async {
        var query = _db.from(_table).select(_withProfile);
        if (column != null) query = query.eq(column, equals!);
        final rows = await query.order('created_at', ascending: ascending);
        return rows.map(Bidet.fromMap).toList();
      });

  @override
  Future<List<Bidet>> fetchApproved() =>
      _fetch(column: 'status', equals: BidetStatus.approved.id);

  /// Oldest first, so nobody waits behind newer submissions.
  @override
  Future<List<Bidet>> fetchPending() => _fetch(
        column: 'status',
        equals: BidetStatus.pending.id,
        ascending: true,
      );

  @override
  Future<List<Bidet>> fetchMine(String userId) =>
      _fetch(column: 'submitted_by', equals: userId);

  @override
  Future<List<Bidet>> fetchAll() => _fetch();

  @override
  Future<Bidet> fetchById(String id) => _guard(() async => Bidet.fromMap(
        await _db.from(_table).select(_withProfile).eq('id', id).single(),
      ));

  @override
  Future<List<NearbyBidet>> findNearby(double latitude, double longitude) =>
      _guard(() async {
        final rows = await _db.rpc('bidets_near', params: {
          'p_lat': latitude,
          'p_lng': longitude,
          'p_radius_m': 120,
        });
        return [
          for (final r in rows as List)
            NearbyBidet.fromMap(r as Map<String, dynamic>),
        ];
      });

  @override
  Future<String> uploadPhoto(Uint8List bytes, String fileName) async {
    final userId = _requireUser('Sign in to add a photo.');
    if (bytes.length > AppConfig.maxPhotoBytes) {
      throw const BidetFailure('That photo is over 5 MB. Try a smaller one.');
    }

    // From the picker's file name, never a path: on web the path is a blob URL.
    final ext = fileName.contains('.')
        ? fileName.split('.').last.toLowerCase()
        : 'jpg';
    final type = switch (ext) {
      'png' || 'webp' || 'heic' => ext,
      _ => 'jpeg',
    };
    final path =
        '$userId/${DateTime.now().microsecondsSinceEpoch}.${type == 'jpeg' ? 'jpg' : type}';

    final bucket = _db.storage.from(AppConfig.storageBucket);
    await bucket.uploadBinary(
      path,
      bytes,
      fileOptions: FileOptions(contentType: 'image/$type'),
    );
    return bucket.getPublicUrl(path);
  }

  @override
  Future<Bidet> add(Bidet bidet, {required String? userId}) {
    if (userId == null) {
      throw const BidetFailure('Sign in to add a bidet.');
    }
    return _guard(() async => Bidet.fromMap(
          await _db
              .from(_table)
              .insert(bidet.toInsert(userId: userId))
              .select()
              .single(),
        ));
  }

  @override
  Future<Bidet> update(Bidet bidet) => _guard(() async {
        final row = await _db
            .from(_table)
            .update(bidet.toDetails())
            .eq('id', bidet.id)
            .select(_withProfile)
            .maybeSingle();
        // Row level security filters rather than fails, so a refused update
        // looks like success with nothing in it.
        if (row == null) {
          throw const BidetFailure(
            'This listing can no longer be edited. It may have just been '
            'reviewed.',
          );
        }
        return Bidet.fromMap(row);
      });

  @override
  Future<void> delete(String id) => _guard(() async {
        final rows = await _db.from(_table).delete().eq('id', id).select('id');
        if (rows.isEmpty) {
          throw const BidetFailure('This listing can no longer be removed.');
        }
      });

  @override
  Future<BidetRating?> fetchMyRating(String bidetId) async {
    final userId = _db.auth.currentUser?.id;
    if (userId == null) return null;
    final row = await _db
        .from('bidet_ratings')
        .select()
        .eq('bidet_id', bidetId)
        .eq('user_id', userId)
        .maybeSingle();
    return row == null ? null : BidetRating.fromMap(row);
  }

  @override
  Future<Set<String>> fetchRatedIds() async {
    final userId = _db.auth.currentUser?.id;
    if (userId == null) return {};
    final rows = await _db
        .from('bidet_ratings')
        .select('bidet_id')
        .eq('user_id', userId);
    return {for (final r in rows) r['bidet_id'].toString()};
  }

  /// The averages are recomputed inside the database, so people rating at the
  /// same time cannot overwrite each other.
  @override
  Future<void> rate(String bidetId, BidetRating rating) =>
      _guard(() async {
        final scores = {
          'p_bidet_id': bidetId,
          'p_cleanliness': rating.cleanliness,
          'p_pressure': rating.pressure,
          'p_accessibility': rating.accessibility,
          'p_privacy': rating.privacy,
        };
        try {
          await _db.rpc('submit_bidet_review',
              params: {...scores, 'p_comment': rating.comment});
        } on PostgrestException catch (e) {
          // Scores alone still work on a database without migration 0006.
          if (e.code != 'PGRST202' || rating.comment.isNotEmpty) rethrow;
          await _db.rpc('submit_bidet_rating', params: scores);
        }
      });

  Future<List<Review>> _reviews(Map<String, dynamic> params) =>
      _guard(() async => [
            for (final r in await _db.rpc('list_reviews', params: params) as List)
              Review.fromMap(r as Map<String, dynamic>),
          ]);

  @override
  Future<List<Review>> fetchReviews({String? bidetId}) =>
      _reviews({'p_bidet_id': bidetId});

  @override
  Future<List<Review>> fetchPendingReviews() =>
      _reviews({'p_status': 'pending', 'p_limit': 100});

  @override
  Future<void> setHelpful(String reviewId, bool helpful) => _guard(
        () => _db.rpc('set_review_helpful', params: {
          'p_review_id': reviewId,
          'p_helpful': helpful,
        }),
      );

  @override
  Future<void> moderateReview(Review review, {required bool approve}) => _guard(
        () => _db.rpc('moderate_review', params: {
          'p_review_id': review.id,
          'p_comment': review.comment,
          'p_approve': approve,
        }),
      );

  @override
  Future<List<Contributor>> fetchTopContributors() => _guard(() async => [
        for (final r in await _db.rpc('top_contributors') as List)
          (
            name: r['username'] as String,
            bidets: (r['bidets'] as num).toInt(),
            reviews: (r['reviews'] as num).toInt(),
          ),
      ]);

  @override
  Future<void> confirm(String bidetId) => _guard(
        () => _db.rpc('confirm_bidet', params: {'p_bidet_id': bidetId}),
      );

  @override
  Future<void> report(String bidetId, ReportKind kind, String? note) {
    final userId = _requireUser('Sign in to report a problem.');
    return _guard(() => _db.from('bidet_reports').insert({
          'bidet_id': bidetId,
          'user_id': userId,
          'kind': kind.id,
          if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
        }));
  }

  @override
  Future<void> approve(String id) => _guard(
        () => _db.rpc('approve_bidet', params: {'p_bidet_id': id}),
      );

  @override
  Future<void> reject(String id, String reason) =>
      _guard(() => _db.rpc('reject_bidet', params: {
            'p_bidet_id': id,
            'p_reason': reason,
          }));

  @override
  Future<List<BidetReport>> fetchOpenReports() => _guard(() async {
        final rows = await _db
            .from('bidet_reports')
            .select('*, profiles(username)')
            .eq('resolved', false)
            .order('created_at');
        return rows.map(BidetReport.fromMap).toList();
      });

  @override
  Future<void> resolveReports(String bidetId) => _guard(
        () => _db
            .from('bidet_reports')
            .update({'resolved': true})
            .eq('bidet_id', bidetId)
            .eq('resolved', false),
      );

  String _requireUser(String message) =>
      _db.auth.currentUser?.id ?? (throw BidetFailure(message));

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on PostgrestException catch (e) {
      throw BidetFailure(describeDatabaseError(e.code, e.message));
    }
  }
}

/// Turns Postgres error codes into something a person can act on.
String describeDatabaseError(String? code, String message) {
  final text = message.toLowerCase();
  if (text.contains('bidets_in_cebu')) {
    return 'That spot is outside Cebu. Move the pin and try again.';
  }
  if (text.contains('bidets_text_lengths')) {
    return 'One of the descriptions is too short or too long.';
  }
  if (text.contains('comment_length')) {
    return 'Comments need 3 to 500 characters.';
  }
  if (code == '42501' || text.contains('row-level security')) {
    return 'You are not allowed to do that. If your session expired, sign out '
        'and back in.';
  }
  return switch (code) {
    '23502' => 'Something required is missing.',
    '23503' => 'Your account is not fully set up. Sign out and back in.',
    '23505' => 'That already exists.',
    // PostgREST: no row matched a single-row request.
    'PGRST116' => 'That bidet could not be found.',
    _ => 'The server could not do that: $message',
  };
}
