import 'parse_utils.dart';

/// A reply that challenges a review, stored in Firestore at
/// `counterReviews/{id}`.
///
class CounterReview {
  const CounterReview({
    required this.id,
    required this.reviewId,
    required this.movieId,
    required this.movieTitle,
    required this.reviewUsername,
    required this.userId,
    required this.username,
    required this.text,
    required this.createdAt,
    this.updatedAt,
    this.likedBy = const <String>[],
    this.dislikedBy = const <String>[],
  });

  /// Builds a counter-review from a Firestore document. [id] is the document
  /// ID. Missing or wrongly typed fields fall back to safe defaults.
  factory CounterReview.fromMap(String id, Map<String, dynamic> map) {
    final String movieTitle = Parse.string(map['movieTitle']).trim();
    final String reviewUsername = Parse.string(map['reviewUsername']).trim();
    final String username = Parse.string(map['username']).trim();
    return CounterReview(
      id: id,
      reviewId: Parse.string(map['reviewId']),
      movieId: Parse.string(map['movieId']),
      movieTitle: movieTitle.isEmpty ? 'Unknown movie' : movieTitle,
      reviewUsername: reviewUsername.isEmpty ? 'unknown' : reviewUsername,
      userId: Parse.string(map['userId']),
      username: username.isEmpty ? 'unknown' : username,
      text: Parse.string(map['text']),
      createdAt: Parse.date(map['createdAt']),
      updatedAt: Parse.optionalDate(map['updatedAt']),
      likedBy: Parse.stringList(map['likedBy']),
      dislikedBy: Parse.stringList(map['dislikedBy']),
    );
  }

  /// Builds a counter-review from plain JSON, where the ID is stored in the
  /// map.
  factory CounterReview.fromJson(Map<String, dynamic> json) =>
      CounterReview.fromMap(Parse.string(json['id']), json);

  /// Firestore document fields. The ID is not included because it is the
  /// document's name, not one of its fields.
  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'reviewId': reviewId,
      'movieId': movieId,
      'movieTitle': movieTitle,
      'reviewUsername': reviewUsername,
      'userId': userId,
      'username': username,
      'text': text,
      'likedBy': likedBy,
      'dislikedBy': dislikedBy,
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

  CounterReview copyWith({
    String? id,
    String? reviewId,
    String? movieId,
    String? movieTitle,
    String? reviewUsername,
    String? userId,
    String? username,
    String? text,
    DateTime? createdAt,
    DateTime? updatedAt,
    List<String>? likedBy,
    List<String>? dislikedBy,
  }) {
    return CounterReview(
      id: id ?? this.id,
      reviewId: reviewId ?? this.reviewId,
      movieId: movieId ?? this.movieId,
      movieTitle: movieTitle ?? this.movieTitle,
      reviewUsername: reviewUsername ?? this.reviewUsername,
      userId: userId ?? this.userId,
      username: username ?? this.username,
      text: text ?? this.text,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      likedBy: likedBy ?? this.likedBy,
      dislikedBy: dislikedBy ?? this.dislikedBy,
    );
  }

  final String id;

  /// ID of the challenged review in the `reviews` collection.
  final String reviewId;

  /// ID of the movie the challenged review belongs to.
  final String movieId;
  final String movieTitle;

  /// Handle of the author of the challenged review.
  final String reviewUsername;

  /// Firebase Auth uid of this counter-review's author.
  final String userId;

  /// This counter-review's author handle, without the leading @.
  final String username;
  final String text;
  final DateTime createdAt;
  final DateTime? updatedAt;

  /// uids of the users who liked / disliked this counter-review.
  final List<String> likedBy;
  final List<String> dislikedBy;

  int get likes => likedBy.length;
  int get dislikes => dislikedBy.length;

  /// Date shown on the counter-review card.
  DateTime get date => createdAt;

  bool isLikedBy(String? uid) => uid != null && likedBy.contains(uid);
  bool isDislikedBy(String? uid) => uid != null && dislikedBy.contains(uid);
  bool isWrittenBy(String? uid) => uid != null && uid == userId;
}
