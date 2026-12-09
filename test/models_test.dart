import 'package:cinedeb/models/counter_review.dart';
import 'package:cinedeb/models/movie.dart';
import 'package:cinedeb/models/parse_utils.dart';
import 'package:cinedeb/models/review.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Parse', () {
    test('reads numbers stored as numbers or text', () {
      expect(Parse.integer(1999), 1999);
      expect(Parse.integer(8.9), 8);
      expect(Parse.integer('1999'), 1999);
      expect(Parse.integer('abc', fallback: -1), -1);
      expect(Parse.integer(null), 0);
      expect(Parse.decimal('8.5'), 8.5);
    });

    test('reads dates in every supported format', () {
      final DateTime date = DateTime(2026, 12, 5, 15, 53, 16);
      expect(Parse.optionalDate(Timestamp.fromDate(date)), date);
      expect(Parse.optionalDate(date), date);
      expect(Parse.optionalDate(date.millisecondsSinceEpoch), date);
      expect(Parse.optionalDate(date.toIso8601String()), date);
      expect(Parse.optionalDate('not a date'), isNull);
      expect(Parse.optionalDate(null), isNull);
    });

    test('keeps only text entries of a list', () {
      expect(
        Parse.stringList(<Object?>['Drama', null, 5, 'Thriller']),
        <String>['Drama', 'Thriller'],
      );
      expect(Parse.stringList('Drama'), isEmpty);
      expect(Parse.stringList(null), isEmpty);
    });
  });

  group('Movie', () {
    // The fight-club document as it is stored in Firestore.
    final Map<String, dynamic> fightClub = <String, dynamic>{
      'createdAt': Timestamp.fromDate(DateTime(2026, 12, 5, 15, 53, 16)),
      'debateCount': 0,
      'genres': <String>['Drama', 'Thriller'],
      'posterUrl': 'https://example.com/fight-club.jpg',
      'ratingTotal': 0,
      'reviewCount': 0,
      'summary': 'A tired office worker starts an underground fight club.',
      'title': 'Fight Club',
      'year': 1999,
    };

    test('fromMap reads every field of a Firestore document', () {
      final Movie movie = Movie.fromMap('fight-club', fightClub);

      expect(movie.id, 'fight-club');
      expect(movie.title, 'Fight Club');
      expect(movie.year, 1999);
      expect(movie.genres, <String>['Drama', 'Thriller']);
      expect(movie.genreLabel, 'Drama · Thriller');
      expect(movie.posterUrl, 'https://example.com/fight-club.jpg');
      expect(movie.reviewCount, 0);
      expect(movie.rating, 0);
      expect(movie.createdAt, DateTime(2026, 12, 5, 15, 53, 16));
    });

    test('rating is the average of the review ratings', () {
      final Movie movie = Movie.fromMap('m', <String, dynamic>{
        'reviewCount': 4,
        'ratingTotal': 34,
      });
      expect(movie.rating, 8.5);
    });

    test('an empty document does not crash and uses defaults', () {
      final Movie movie = Movie.fromMap('empty', <String, dynamic>{});

      expect(movie.title, 'Untitled');
      expect(movie.year, 0);
      expect(movie.genres, isEmpty);
      expect(movie.posterUrl, isNull);
      expect(movie.summary, '');
      expect(movie.rating, 0);
      expect(movie.createdAt, isNull);
    });

    test('wrongly typed fields do not crash', () {
      final Movie movie = Movie.fromMap('bad', <String, dynamic>{
        'title': 42,
        'year': '1999',
        'genres': 'Drama',
        'posterUrl': 7,
        'reviewCount': -3,
        'ratingTotal': 'lots',
        'createdAt': 'yesterday',
      });

      expect(movie.title, '42');
      expect(movie.year, 1999);
      expect(movie.genres, isEmpty);
      expect(movie.posterUrl, '7');
      expect(movie.reviewCount, 0);
      expect(movie.rating, 0);
      expect(movie.createdAt, isNull);
    });

    test('toMap and fromMap give back the same movie', () {
      final Movie movie = Movie.fromMap('fight-club', fightClub);
      final Movie copy = Movie.fromMap(movie.id, movie.toMap());

      expect(copy.toMap(), movie.toMap());
      expect(copy.toMap().containsKey('id'), isFalse);
    });

    test('toJson and fromJson give back the same movie', () {
      final Movie movie = Movie.fromMap('fight-club', fightClub);
      final Map<String, dynamic> json = movie.toJson();

      expect(json['id'], 'fight-club');
      expect(json['createdAt'], isA<String>());
      expect(Movie.fromJson(json).toJson(), json);
    });
  });

  group('Review', () {
    final Map<String, dynamic> document = <String, dynamic>{
      'movieId': 'fight-club',
      'movieTitle': 'Fight Club',
      'userId': 'u1',
      'username': 'filmbuff',
      'rating': 9,
      'text': 'The twist still works on a second watch.',
      'likedBy': <String>['u2', 'u3'],
      'dislikedBy': <String>['u4'],
      'counterCount': 3,
      'createdAt': Timestamp.fromDate(DateTime(2026, 12, 6)),
      'updatedAt': null,
    };

    test('fromMap reads every field', () {
      final Review review = Review.fromMap('fight-club_u1', document);

      expect(review.id, 'fight-club_u1');
      expect(review.movieId, 'fight-club');
      expect(review.movieTitle, 'Fight Club');
      expect(review.userId, 'u1');
      expect(review.username, 'filmbuff');
      expect(review.rating, 9);
      expect(review.likes, 2);
      expect(review.dislikes, 1);
      expect(review.counterCount, 3);
      expect(review.date, DateTime(2026, 12, 6));
      expect(review.updatedAt, isNull);
    });

    test('knows who liked it and who wrote it', () {
      final Review review = Review.fromMap('fight-club_u1', document);

      expect(review.isLikedBy('u2'), isTrue);
      expect(review.isDislikedBy('u4'), isTrue);
      expect(review.isLikedBy('u4'), isFalse);
      expect(review.isLikedBy(null), isFalse);
      expect(review.isWrittenBy('u1'), isTrue);
      expect(review.isWrittenBy('u2'), isFalse);
    });

    test('an empty document does not crash and uses defaults', () {
      final Review review = Review.fromMap('r', <String, dynamic>{});

      expect(review.username, 'unknown');
      expect(review.movieTitle, 'Unknown movie');
      expect(review.rating, Review.minRating);
      expect(review.likes, 0);
      expect(review.counterCount, 0);
      expect(review.text, '');
    });

    test('rating is kept between 1 and 10', () {
      expect(Review.fromMap('r', <String, dynamic>{'rating': 42}).rating, 10);
      expect(Review.fromMap('r', <String, dynamic>{'rating': -1}).rating, 1);
    });

    test('a review without a server time yet gets the current time', () {
      final Review review = Review.fromMap('r', <String, dynamic>{
        'createdAt': null,
      });
      expect(
        DateTime.now().difference(review.createdAt).inSeconds.abs(),
        lessThan(5),
      );
    });

    test('document ID is built from the movie and the user', () {
      expect(
        Review.docIdFor(movieId: 'fight-club', userId: 'u1'),
        'fight-club_u1',
      );
    });

    test('toMap / fromMap and toJson / fromJson round trips', () {
      final Review review = Review.fromMap('fight-club_u1', document);

      expect(Review.fromMap(review.id, review.toMap()).toMap(), review.toMap());

      final Map<String, dynamic> json = review.toJson();
      expect(json['id'], 'fight-club_u1');
      expect(json['createdAt'], isA<String>());
      expect(Review.fromJson(json).toJson(), json);
    });
  });

  group('CounterReview', () {
    final Map<String, dynamic> document = <String, dynamic>{
      'reviewId': 'fight-club_u1',
      'movieId': 'fight-club',
      'movieTitle': 'Fight Club',
      'reviewUsername': 'filmbuff',
      'userId': 'u2',
      'username': 'debater',
      'text': 'The twist is obvious from the first scene.',
      'likedBy': <String>['u1'],
      'createdAt': Timestamp.fromDate(DateTime(2026, 12, 7)),
    };

    test('fromMap reads every field', () {
      final CounterReview counter = CounterReview.fromMap('c1', document);

      expect(counter.id, 'c1');
      expect(counter.reviewId, 'fight-club_u1');
      expect(counter.movieTitle, 'Fight Club');
      expect(counter.reviewUsername, 'filmbuff');
      expect(counter.username, 'debater');
      expect(counter.likes, 1);
      expect(counter.dislikes, 0);
      expect(counter.date, DateTime(2026, 12, 7));
      expect(counter.isWrittenBy('u2'), isTrue);
    });

    test('an empty document does not crash and uses defaults', () {
      final CounterReview counter = CounterReview.fromMap('c', {});

      expect(counter.username, 'unknown');
      expect(counter.reviewUsername, 'unknown');
      expect(counter.likes, 0);
    });

    test('toMap / fromMap and toJson / fromJson round trips', () {
      final CounterReview counter = CounterReview.fromMap('c1', document);

      expect(
        CounterReview.fromMap(counter.id, counter.toMap()).toMap(),
        counter.toMap(),
      );
      final Map<String, dynamic> json = counter.toJson();
      expect(CounterReview.fromJson(json).toJson(), json);
    });
  });
}
