import 'parse_utils.dart';

/// A review of a movie, stored in Firestore at `reviews/{id}`.
///
/// A user can review each movie only once, so the document ID is built from
/// the movie and the user (see [docIdFor]). The movie title and the author's
/// handle are copied into the review so that lists of reviews can be shown
/// without reading the movie or user documents too.
class Review {
  const Review({
    required this.id,
    required this.movieId,
    required this.movieTitle,
    required this.userId,
    required this.username,
    required this.rating,
    required this.text,
    required this.createdAt,
    this.updatedAt,
    this.likedBy = const <String>[],
    this.dislikedBy = const <String>[],
    this.counterCount = 0,
  });

  /// Builds a review from a Firestore document. [id] is the document ID.
  /// Missing or wrongly typed fields fall back to safe defaults.
  factory Review.fromMap(String id, Map<String, dynamic> map) {
    final String movieTitle = Parse.string(map['movieTitle']).trim();
    final String username = Parse.string(map['username']).trim();
    final int counterCount = Parse.integer(map['counterCount']);
    return Review(
      id: id,
      movieId: Parse.string(map['movieId']),
      movieTitle: movieTitle.isEmpty ? 'Unknown movie' : movieTitle,
      userId: Parse.string(map['userId']),
      username: username.isEmpty ? 'unknown' : username,
      rating: Parse.integer(map['rating']).clamp(minRating, maxRating),
      text: Parse.string(map['text']),
      createdAt: Parse.date(map['createdAt']),
      updatedAt: Parse.optionalDate(map['updatedAt']),
      likedBy: Parse.stringList(map['likedBy']),
      dislikedBy: Parse.stringList(map['dislikedBy']),
      counterCount: counterCount < 0 ? 0 : counterCount,
    );
  }

  /// Builds a review from plain JSON, where the ID is stored in the map.
  factory Review.fromJson(Map<String, dynamic> json) =>
      Review.fromMap(Parse.string(json['id']), json);

  static const int minRating = 1;
  static const int maxRating = 10;

  /// Document ID for [userId]'s review of [movieId]
  static String docIdFor({required String movieId, required String userId}) =>
      '${movieId}_$userId';

  /// Firestore document fields. The ID is not included because it is the
  /// document's name, not one of its fields.
  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'movieId': movieId,
      'movieTitle': movieTitle,
      'userId': userId,
      'username': username,
      'rating': rating,
      'text': text,
      'likedBy': likedBy,
      'dislikedBy': dislikedBy,
      'counterCount': counterCount,
      'createdAt': Parse.toTimestamp(createdAt),
      'updatedAt': Parse.toTimestamp(updatedAt),
    };
  }

  /// Plain JSON with the ID included and dates as ISO-8601 text.
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      ...toMap(),
      'createdAt': Parse.toIsoString(createdAt),
      'updatedAt': Parse.toIsoString(updatedAt),
    };
  }

  Review copyWith({
    String? id,
    String? movieId,
    String? movieTitle,
    String? userId,
    String? username,
    int? rating,
    String? text,
    DateTime? createdAt,
    DateTime? updatedAt,
    List<String>? likedBy,
    List<String>? dislikedBy,
    int? counterCount,
  }) {
    return Review(
      id: id ?? this.id,
      movieId: movieId ?? this.movieId,
      movieTitle: movieTitle ?? this.movieTitle,
      userId: userId ?? this.userId,
      username: username ?? this.username,
      rating: rating ?? this.rating,
      text: text ?? this.text,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      likedBy: likedBy ?? this.likedBy,
      dislikedBy: dislikedBy ?? this.dislikedBy,
      counterCount: counterCount ?? this.counterCount,
    );
  }

  final String id;

  /// ID of the reviewed movie in the `movies` collection.
  final String movieId;
  final String movieTitle;

  /// Firebase Auth uid of the author.
  final String userId;

  /// The author's handle, without the leading @.
  final String username;

  /// Rating from 1 to 10.
  final int rating;
  final String text;
  final DateTime createdAt;

  /// Set when the author edits the review.
  final DateTime? updatedAt;

  /// uids of the users who liked / disliked this review.
  final List<String> likedBy;
  final List<String> dislikedBy;

  /// Number of counter-reviews written against this review.
  final int counterCount;

  int get likes => likedBy.length;
  int get dislikes => dislikedBy.length;

  /// Date shown on the review card.
  DateTime get date => createdAt;

  bool isLikedBy(String? uid) => uid != null && likedBy.contains(uid);
  bool isDislikedBy(String? uid) => uid != null && dislikedBy.contains(uid);
  bool isWrittenBy(String? uid) => uid != null && uid == userId;
}
