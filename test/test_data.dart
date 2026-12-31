// Shared test data and fakes. The data is written as raw maps and turned into model objects with
// `fromMap`, so the tests also go through the JSON parsing code.

import 'dart:async';

import 'package:cinedeb/models/app_user.dart';
import 'package:cinedeb/models/counter_review.dart';
import 'package:cinedeb/models/movie.dart';
import 'package:cinedeb/models/review.dart';
import 'package:cinedeb/providers/auth_provider.dart';
import 'package:cinedeb/providers/movie_provider.dart';
import 'package:cinedeb/providers/user_reviews_provider.dart';
import 'package:cinedeb/services/movie_service.dart';
import 'package:cinedeb/services/review_service.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

List<String> _uids(String prefix, int count) =>
    List<String>.generate(count, (int i) => '$prefix$i');

/// Inception (8.4), Parasite (8.6) and Whiplash (8.5).
final List<Movie> testMovies = <Movie>[
  Movie.fromMap('inception', <String, dynamic>{
    'title': 'Inception',
    'year': 2010,
    'genres': <String>['Sci-Fi', 'Action'],
    'reviewCount': 124,
    'ratingTotal': 1042,
    'debateCount': 38,
    'summary':
        "A thief who steals secrets from people's dreams is offered "
        'one last job: instead of stealing an idea, he has to plant one.',
  }),
  Movie.fromMap('parasite', <String, dynamic>{
    'title': 'Parasite',
    'year': 2019,
    'genres': <String>['Thriller', 'Drama'],
    'reviewCount': 88,
    'ratingTotal': 757,
    'debateCount': 30,
    'summary': 'A poor family gets hired one by one by a rich household.',
  }),
  Movie.fromMap('whiplash', <String, dynamic>{
    'title': 'Whiplash',
    'year': 2014,
    'genres': <String>['Drama', 'Music'],
    'reviewCount': 59,
    'ratingTotal': 502,
    'debateCount': 12,
    'summary': 'A young jazz drummer is pushed to his limits by his teacher.',
  }),
];

/// Three reviews of Inception, by u1, u2 and u3.
final List<Review> testReviews = <Review>[
  Review.fromMap('inception_u1', <String, dynamic>{
    'movieId': 'inception',
    'movieTitle': 'Inception',
    'userId': 'u1',
    'username': 'username01',
    'rating': 8,
    'text': 'The story is strong and the ending stays with you for days.',
    'likedBy': _uids('a', 12),
    'dislikedBy': _uids('b', 3),
    'counterCount': 5,
    'createdAt': DateTime(2026, 11, 12),
  }),
  Review.fromMap('inception_u2', <String, dynamic>{
    'movieId': 'inception',
    'movieTitle': 'Inception',
    'userId': 'u2',
    'username': 'username02',
    'rating': 4,
    'text': 'Looks great but the plot is too confusing for me.',
    'likedBy': _uids('c', 8),
    'dislikedBy': _uids('d', 6),
    'counterCount': 2,
    'createdAt': DateTime(2026, 11, 10),
  }),
  Review.fromMap('inception_u3', <String, dynamic>{
    'movieId': 'inception',
    'movieTitle': 'Inception',
    'userId': 'u3',
    'username': 'username03',
    'rating': 7,
    'text': 'Good acting and music. The middle part is a bit slow.',
    'likedBy': _uids('e', 4),
    'dislikedBy': _uids('f', 1),
    'counterCount': 0,
    'createdAt': DateTime(2026, 11, 13),
  }),
];

/// Two counter-reviews on username01's review; the second is by u2.
final List<CounterReview> testCounterReviews = <CounterReview>[
  CounterReview.fromMap('c1', <String, dynamic>{
    'reviewId': 'inception_u1',
    'movieId': 'inception',
    'movieTitle': 'Inception',
    'reviewUsername': 'username01',
    'userId': 'u4',
    'username': 'debater01',
    'text': 'I disagree. The plot is not confusing if you pay attention.',
    'likedBy': _uids('g', 6),
    'createdAt': DateTime(2026, 11, 14),
  }),
  CounterReview.fromMap('c2', <String, dynamic>{
    'reviewId': 'inception_u1',
    'movieId': 'inception',
    'movieTitle': 'Inception',
    'reviewUsername': 'username01',
    'userId': 'u2',
    'username': 'username02',
    'text': 'Fair points, but the music alone makes it worth more.',
    'createdAt': DateTime(2026, 11, 15),
  }),
];

/// Returns a fixed movie list instead of reading Firestore. With [fail] set
/// the stream sends an error, and with [neverLoads] it never sends anything,
/// to test the error and loading states. With [updates] set, the lists added
/// to it are sent instead, for example to go offline and back online.
class FakeMovieService extends MovieService {
  FakeMovieService({
    List<Movie>? movies,
    this.fail = false,
    this.neverLoads = false,
    this.updates,
  }) : movies = movies ?? testMovies;

  final List<Movie> movies;
  bool fail;
  final bool neverLoads;
  final StreamController<MovieListUpdate>? updates;

  /// How many times the movies were requested.
  int watchCount = 0;

  @override
  Stream<MovieListUpdate> watchMovies(String uid) {
    watchCount++;
    if (updates != null) return updates!.stream;
    if (neverLoads) return StreamController<MovieListUpdate>().stream;
    if (fail) {
      return Stream<MovieListUpdate>.error(Exception('Firestore is offline'));
    }
    return Stream<MovieListUpdate>.value(
      MovieListUpdate(movies: List<Movie>.of(movies)),
    );
  }
}

/// Returns fixed lists instead of reading Firestore, and records writes in
/// [writes] instead of saving them. With [fail] set every stream sends an
/// error, and with [failWrites] every write fails, to test the error messages.
class FakeReviewService extends ReviewService {
  FakeReviewService({
    List<Review>? reviews,
    List<CounterReview>? counterReviews,
    this.fail = false,
  }) : reviews = reviews ?? testReviews,
       counterReviews = counterReviews ?? testCounterReviews;

  final List<Review> reviews;
  final List<CounterReview> counterReviews;
  final bool fail;

  Stream<List<T>> _emit<T>(Iterable<T> items) => fail
      ? Stream<List<T>>.error(Exception('Firestore is offline'))
      : Stream<List<T>>.value(items.toList());

  @override
  Stream<List<Review>> watchReviewsForMovie(String movieId) =>
      _emit(reviews.where((Review r) => r.movieId == movieId));

  @override
  Stream<List<Review>> watchReviewsByUser(String userId) =>
      _emit(reviews.where((Review r) => r.userId == userId));

  @override
  Stream<List<Review>> watchHotDebates({int limit = 3}) {
    final List<Review> debated =
        reviews.where((Review r) => r.counterCount > 0).toList()..sort(
          (Review a, Review b) => b.counterCount.compareTo(a.counterCount),
        );
    return _emit(debated.take(limit));
  }

  @override
  Stream<List<CounterReview>> watchCounterReviewsFor(String reviewId) =>
      _emit(counterReviews.where((CounterReview c) => c.reviewId == reviewId));

  @override
  Stream<List<CounterReview>> watchCounterReviewsByUser(String userId) =>
      _emit(counterReviews.where((CounterReview c) => c.userId == userId));

  @override
  Stream<Review?> watchReview(String reviewId) {
    if (fail) return Stream<Review?>.error(Exception('Firestore is offline'));
    final Iterable<Review> found =
        reviews.where((Review r) => r.id == reviewId);
    return Stream<Review?>.value(found.isEmpty ? null : found.first);
  }

  // ---- writes: recorded instead of sent to Firestore

  /// Every write the screens asked for, in order, e.g. "save inception_u2".
  final List<String> writes = <String>[];

  /// When true, every write fails the same way the real service does.
  bool failWrites = false;

  Future<void> _record(String entry) async {
    if (failWrites) {
      throw const ReviewServiceException('Could not save. Please try again.');
    }
    writes.add(entry);
  }

  @override
  Future<void> saveReview(Review review) => _record('save ${review.id}');

  @override
  Future<void> deleteReview(Review review) => _record('delete ${review.id}');

  @override
  Future<void> toggleReviewLike(Review review, String uid) =>
      _record('like ${review.id}');

  @override
  Future<void> toggleReviewDislike(Review review, String uid) =>
      _record('dislike ${review.id}');

  @override
  Future<void> addCounterReview(CounterReview counter) =>
      _record('counter on ${counter.reviewId}');

  @override
  Future<void> deleteCounterReview(CounterReview counter) =>
      _record('delete ${counter.id}');

  @override
  Future<void> toggleCounterLike(CounterReview counter, String uid) =>
      _record('like ${counter.id}');

  @override
  Future<void> toggleCounterDislike(CounterReview counter, String uid) =>
      _record('dislike ${counter.id}');
}

/// An [AuthProvider] that is already signed in as [user], without Firebase.
class FakeAuthProvider extends AuthProvider {
  FakeAuthProvider(this._signedInUser);

  final AppUser _signedInUser;

  @override
  AppUser? get user => _signedInUser;

  @override
  bool get isAuthenticated => true;

  @override
  String? get currentUid => _signedInUser.uid;

  @override
  String get currentHandle => _signedInUser.handle;
}

/// username02 (uid u2), who wrote one review and one counter-review.
final AppUser testUser = AppUser(
  uid: 'u2',
  handle: 'username02',
  email: 'username02@example.com',
  createdAt: DateTime(2026, 9, 1),
);

/// Puts the providers the screens need above [child].
///
/// The movie and user-review providers start loading here, before the first
/// frame, so the screens already have the fake data when they are built.
Widget withProviders(
  Widget child, {
  ReviewService? reviewService,
  MovieService? movieService,
  AppUser? signedInAs,
}) {
  final ReviewService reviews = reviewService ?? FakeReviewService();
  final MovieProvider movies = MovieProvider(
    movieService: movieService ?? FakeMovieService(),
  )..updateUser(signedInAs?.uid ?? 'test-user');
  final UserReviewsProvider userReviews = UserReviewsProvider(
    reviewService: reviews,
  )..updateUser(signedInAs?.uid);

  return MultiProvider(
    providers: <SingleChildWidget>[
      Provider<ReviewService>.value(value: reviews),
      ChangeNotifierProvider<MovieProvider>.value(value: movies),
      ChangeNotifierProvider<UserReviewsProvider>.value(value: userReviews),
      if (signedInAs != null)
        ChangeNotifierProvider<AuthProvider>.value(
          value: FakeAuthProvider(signedInAs),
        ),
    ],
    child: child,
  );
}
