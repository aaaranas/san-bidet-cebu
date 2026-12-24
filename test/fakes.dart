import 'dart:async';
import 'dart:typed_data';

import 'package:latlong2/latlong.dart';
import 'package:san_bidet_cebu/data/auth_repository.dart';
import 'package:san_bidet_cebu/data/bidet_repository.dart';
import 'package:san_bidet_cebu/data/models/bidet.dart';
import 'package:san_bidet_cebu/services/location_service.dart';

Bidet makeBidet({
  String id = 'b1',
  String placeName = 'SM City Cebu',
  String floor = '3rd floor',
  BidetType type = BidetType.sprayHose,
  double latitude = 10.3157,
  double longitude = 123.8854,
  double rating = 0,
  int ratingCount = 0,
  BidetStatus status = BidetStatus.approved,
  AccessType accessType = AccessType.public,
  OpeningHours hours = const OpeningHours.unknown(),
  String? feeNote,
  Set<Amenity> amenities = const {},
  String? rejectionReason,
  String? submittedBy,
  String? submittedByUsername,
  int confirmCount = 0,
  DateTime? lastConfirmedAt,
  DateTime? createdAt,
}) =>
    Bidet(
      id: id,
      placeName: placeName,
      floor: floor,
      type: type,
      latitude: latitude,
      longitude: longitude,
      rating: rating,
      ratingCount: ratingCount,
      cleanlinessRating: rating,
      pressureRating: rating,
      accessibilityRating: rating,
      privacyRating: rating,
      createdAt: createdAt ?? DateTime.utc(2026, 1, 1),
      status: status,
      accessType: accessType,
      hours: hours,
      feeNote: feeNote,
      amenities: amenities,
      rejectionReason: rejectionReason,
      submittedBy: submittedBy,
      submittedByUsername: submittedByUsername,
      confirmCount: confirmCount,
      lastConfirmedAt: lastConfirmedAt,
    );

/// In-memory backend. Also drives `tool/demo.dart`.
class FakeBidetRepository implements BidetRepository {
  FakeBidetRepository([List<Bidet> bidets = const []]) : rows = [...bidets];

  final List<Bidet> rows;
  final _changes = StreamController<void>.broadcast();

  /// Set to make every call fail, as if offline.
  Object? failWith;
  Object? failUploadWith;

  final Map<String, BidetRating> myRatings = {};
  final List<BidetReport> reports = [];
  final List<String> confirmed = [];
  final List<String> calls = [];
  List<NearbyBidet> nearby = const [];
  String? lastRejectReason;

  Future<void> _call(String name) async {
    calls.add(name);
    if (failWith != null) throw failWith!;
  }

  void _replace(String id, Bidet Function(Bidet) change) {
    final i = rows.indexWhere((b) => b.id == id);
    if (i < 0) throw const BidetFailure('That bidet could not be found.');
    rows[i] = change(rows[i]);
    _changes.add(null);
  }

  List<Bidet> _where(BidetStatus s) =>
      rows.where((b) => b.status == s).toList();

  @override
  Stream<List<Bidet>> watchApproved() async* {
    if (failWith != null) throw failWith!;
    yield _where(BidetStatus.approved);
    yield* _changes.stream.map((_) => _where(BidetStatus.approved));
  }

  @override
  Future<List<Bidet>> fetchApproved() async {
    await _call('fetchApproved');
    return _where(BidetStatus.approved);
  }

  @override
  Future<List<Bidet>> fetchPending() async {
    await _call('fetchPending');
    return _where(BidetStatus.pending);
  }

  @override
  Future<List<Bidet>> fetchAll() async {
    await _call('fetchAll');
    return [...rows];
  }

  @override
  Future<Bidet> fetchById(String id) async {
    await _call('fetchById');
    return rows.firstWhere((b) => b.id == id);
  }

  @override
  Future<List<Bidet>> fetchMine(String userId) async {
    await _call('fetchMine');
    return rows.where((b) => b.submittedBy == userId).toList();
  }

  @override
  Future<List<NearbyBidet>> findNearby(double lat, double lng) async {
    await _call('findNearby');
    return nearby;
  }

  @override
  Future<String> uploadPhoto(Uint8List bytes, String fileName) async {
    await _call('uploadPhoto');
    if (failUploadWith != null) throw failUploadWith!;
    return 'https://example.test/$fileName';
  }

  @override
  Future<Bidet> add(Bidet bidet, {required String? userId}) async {
    await _call('add');
    if (userId == null) throw const BidetFailure('Sign in to add a bidet.');
    final created = Bidet.fromMap({
      ...bidet.toRow(),
      'id': 'new-${rows.length}',
      'status': 'pending',
      'submitted_by': userId,
    });
    rows.add(created);
    return created;
  }

  @override
  Future<Bidet> update(Bidet bidet) async {
    await _call('update');
    _replace(
      bidet.id,
      (old) => Bidet.fromMap({
        ...old.toRow(),
        ...bidet.toDetails(),
        'submitted_by': old.submittedBy,
        // As the database does for contributors.
        'status': old.status == BidetStatus.approved ? 'approved' : 'pending',
      }),
    );
    return rows.firstWhere((b) => b.id == bidet.id);
  }

  @override
  Future<void> delete(String id) async {
    await _call('delete');
    rows.removeWhere((b) => b.id == id);
    _changes.add(null);
  }

  @override
  Future<BidetRating?> fetchMyRating(String bidetId) async {
    await _call('fetchMyRating');
    return myRatings[bidetId];
  }

  @override
  Future<Set<String>> fetchRatedIds() async {
    await _call('fetchRatedIds');
    return myRatings.keys.toSet();
  }

  final List<Review> reviews = [];
  final List<Review> pendingReviews = [];
  List<Contributor> contributors = const [];

  @override
  Future<void> rate(String bidetId, BidetRating rating) async {
    await _call('rate');
    myRatings[bidetId] = rating;
    if (rating.comment.isEmpty) return;
    pendingReviews.add(Review(
      id: 'mine-$bidetId',
      bidetId: bidetId,
      placeName: rows.firstWhere((b) => b.id == bidetId).placeName,
      author: 'tester',
      rating: rating,
      createdAt: DateTime.now(),
      isMine: true,
    ));
  }

  @override
  Future<List<Review>> fetchReviews({String? bidetId}) async {
    await _call('fetchReviews');
    return [
      for (final r in reviews)
        if (bidetId == null || r.bidetId == bidetId) r,
    ];
  }

  @override
  Future<List<Review>> fetchPendingReviews() async {
    await _call('fetchPendingReviews');
    return [...pendingReviews];
  }

  @override
  Future<void> setHelpful(String reviewId, bool helpful) async {
    await _call('setHelpful');
    final i = reviews.indexWhere((r) => r.id == reviewId);
    reviews[i] = reviews[i].withHelpful(helpful);
  }

  @override
  Future<void> moderateReview(Review review, {required bool approve}) async {
    await _call('moderateReview');
    pendingReviews.removeWhere((r) => r.id == review.id);
    if (approve) reviews.insert(0, review);
  }

  @override
  Future<List<Contributor>> fetchTopContributors() async {
    await _call('fetchTopContributors');
    return contributors;
  }

  @override
  Future<void> confirm(String bidetId) async {
    await _call('confirm');
    confirmed.add(bidetId);
    _replace(
      bidetId,
      (b) => Bidet.fromMap({
        ...b.toRow(),
        'confirm_count': b.confirmCount + 1,
        'last_confirmed_at': DateTime.now().toIso8601String(),
      }),
    );
  }

  @override
  Future<void> report(String bidetId, ReportKind kind, String? note) async {
    await _call('report');
    reports.add(BidetReport(
      id: 'r${reports.length}',
      bidetId: bidetId,
      kind: kind,
      createdAt: DateTime.now(),
      note: note,
      reporter: 'reporter',
    ));
  }

  @override
  Future<void> approve(String id) async {
    await _call('approve');
    _replace(id, (b) => b.copyWith(status: BidetStatus.approved));
  }

  @override
  Future<void> reject(String id, String reason) async {
    await _call('reject');
    lastRejectReason = reason;
    _replace(
      id,
      (b) => b.copyWith(status: BidetStatus.rejected, rejectionReason: reason),
    );
  }

  @override
  Future<List<BidetReport>> fetchOpenReports() async {
    await _call('fetchOpenReports');
    return [...reports];
  }

  @override
  Future<void> resolveReports(String bidetId) async {
    await _call('resolveReports');
    reports.removeWhere((r) => r.bidetId == bidetId);
  }
}

class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({AppUser? user}) : _user = user;

  static const member = AppUser(id: 'u1', email: 'a@b.com', username: 'tester');
  static const moderator =
      AppUser(id: 'm1', email: 'm@b.com', username: 'mod', isAdmin: true);

  AppUser? _user;
  final _changes = StreamController<AppUser?>.broadcast();

  /// Who a successful sign-in produces.
  AppUser signsInAs = member;
  AuthFailure? failure;
  SignUpOutcome signUpOutcome = SignUpOutcome.signedIn;
  String? resetSentTo;
  String? newPassword;

  void _set(AppUser? user) {
    _user = user;
    _changes.add(user);
  }

  @override
  AppUser? get currentUser => _user;

  @override
  Stream<AppUser?> watchUser() async* {
    yield _user;
    yield* _changes.stream;
  }

  @override
  Future<AppUser> signIn(String email, String password) async {
    if (failure != null) throw failure!;
    // As in production, the stream reports it slightly later.
    Timer.run(() => _set(signsInAs));
    return signsInAs;
  }

  @override
  Future<SignUpOutcome> signUp(
    String email,
    String password, {
    required String username,
  }) async {
    if (failure != null) throw failure!;
    if (signUpOutcome == SignUpOutcome.signedIn) {
      Timer.run(() => _set(signsInAs));
    }
    return signUpOutcome;
  }

  /// Where the last Google sign-in asked to return to; '' for nowhere.
  String? googleFrom;

  @override
  Future<void> signInWithGoogle({String? from}) async {
    if (failure != null) throw failure!;
    googleFrom = from ?? '';
    Timer.run(() => _set(signsInAs));
  }

  @override
  Future<void> sendPasswordReset(String email) async => resetSentTo = email;

  @override
  Future<void> updatePassword(String password) async => newPassword = password;

  @override
  Future<void> signOut() async => _set(null);
}

class FakeLocationService implements LocationService {
  FakeLocationService({this.point, this.error, this.granted = false});

  LatLng? point;
  LocationError? error;
  bool granted;
  int requests = 0;

  @override
  Future<bool> isGranted() async => granted;

  @override
  Future<LocationResult> locate() async {
    requests++;
    return point == null
        ? (point: null, error: error ?? LocationError.denied)
        : (point: point, error: null);
  }
}
