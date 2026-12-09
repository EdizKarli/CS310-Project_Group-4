import 'parse_utils.dart';

/// A movie stored in Firestore at `movies/{id}`
///
/// The rating is not stored directly: each movie keeps the sum of all review
/// ratings ([ratingTotal]) and the number of reviews ([reviewCount]), and the
/// average is worked out from those two numbers.
class Movie {
  const Movie({
    required this.id,
    required this.title,
    required this.year,
    required this.genres,
    this.posterUrl,
    this.summary = '',
    this.reviewCount = 0,
    this.ratingTotal = 0,
    this.debateCount = 0,
    this.createdAt,
  });

  /// Builds a movie from a Firestore document. [id] is the document ID.
  /// Missing or wrongly typed fields fall back to safe defaults.
  factory Movie.fromMap(String id, Map<String, dynamic> map) {
    final String title = Parse.string(map['title']).trim();
    return Movie(
      id: id,
      title: title.isEmpty ? 'Untitled' : title,
      year: Parse.integer(map['year']),
      genres: Parse.stringList(map['genres']),
      posterUrl: Parse.optionalString(map['posterUrl']),
      summary: Parse.string(map['summary']).trim(),
      reviewCount: _notNegative(Parse.integer(map['reviewCount'])),
      ratingTotal: _notNegative(Parse.integer(map['ratingTotal'])),
      debateCount: _notNegative(Parse.integer(map['debateCount'])),
      createdAt: Parse.optionalDate(map['createdAt']),
    );
  }

  /// Builds a movie from plain JSON, where the ID is stored in the map.
  factory Movie.fromJson(Map<String, dynamic> json) =>
      Movie.fromMap(Parse.string(json['id']), json);

  /// Firestore document fields.
  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'title': title,
      'year': year,
      'genres': genres,
      'posterUrl': posterUrl,
      'summary': summary,
      'reviewCount': reviewCount,
      'ratingTotal': ratingTotal,
      'debateCount': debateCount,
      if (createdAt != null) 'createdAt': Parse.toTimestamp(createdAt),
    };
  }

  /// Plain JSON with the ID included and dates as ISO-8601 text.
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      ...toMap(),
      'createdAt': Parse.toIsoString(createdAt),
    };
  }

  Movie copyWith({
    String? id,
    String? title,
    int? year,
    List<String>? genres,
    String? posterUrl,
    String? summary,
    int? reviewCount,
    int? ratingTotal,
    int? debateCount,
    DateTime? createdAt,
  }) {
    return Movie(
      id: id ?? this.id,
      title: title ?? this.title,
      year: year ?? this.year,
      genres: genres ?? this.genres,
      posterUrl: posterUrl ?? this.posterUrl,
      summary: summary ?? this.summary,
      reviewCount: reviewCount ?? this.reviewCount,
      ratingTotal: ratingTotal ?? this.ratingTotal,
      debateCount: debateCount ?? this.debateCount,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  final String id;
  final String title;
  final int year;
  final List<String> genres;
  final String? posterUrl;

  /// Short plot description shown on the Movie Detail screen.
  final String summary;

  /// Number of reviews written for this movie.
  final int reviewCount;

  /// Sum of the ratings (1–10) of all reviews of this movie.
  final int ratingTotal;

  /// Number of counter-reviews written on this movie's reviews.
  final int debateCount;

  /// When the movie was added to Firestore, if known.
  final DateTime? createdAt;

  /// Average CineDeb rating out of 10, or 0 when there are no reviews yet.
  double get rating => reviewCount == 0 ? 0 : ratingTotal / reviewCount;

  static int _notNegative(int value) => value < 0 ? 0 : value;

  /// e.g. "Sci-Fi · Action"
  String get genreLabel => genres.join(' · ');

  /// True if the search text matches the title, year or a genre.
  /// A number up to 10 (e.g. "8" or "8.5") matches movies rated at least that.
  bool matchesQuery(String query) {
    final String q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    if (title.toLowerCase().contains(q)) return true;
    if (year.toString().contains(q)) return true;
    if (genres.any((String g) => g.toLowerCase().contains(q))) return true;

    final double? minRating = double.tryParse(q);
    return minRating != null && minRating <= 10 && rating >= minRating;
  }
}

/// Release year filter on the Search Results screen.
enum YearFilter {
  any('Any'),
  from2020('2020s'),
  from2010('2010s'),
  from2000('2000s'),
  before2000('Before 2000');

  const YearFilter(this.label);

  final String label;

  bool matches(int year) {
    switch (this) {
      case YearFilter.any:
        return true;
      case YearFilter.from2020:
        return year >= 2020;
      case YearFilter.from2010:
        return year >= 2010 && year < 2020;
      case YearFilter.from2000:
        return year >= 2000 && year < 2010;
      case YearFilter.before2000:
        return year < 2000;
    }
  }
}

/// Minimum average rating filter on the Search Results screen.
enum RatingFilter {
  any('Any', 0),
  sevenPlus('7+', 7),
  eightPlus('8+', 8),
  eightHalfPlus('8.5+', 8.5);

  const RatingFilter(this.label, this.minRating);

  final String label;
  final double minRating;
}

/// Every genre used by [movies], sorted A–Z.
List<String> allGenres(List<Movie> movies) {
  final Set<String> genres = <String>{
    for (final Movie movie in movies) ...movie.genres,
  };
  return genres.toList()..sort();
}

/// Ways a list of movies can be ordered (used on Home and Search Results).
enum MovieSort {
  popular('Popular'),
  rating('Highest rating'),
  newest('Newest'),
  title('Title A–Z');

  const MovieSort(this.label);

  final String label;
}

/// Returns a new list with [movies] ordered by [sort].
List<Movie> sortMovies(List<Movie> movies, MovieSort sort) {
  final List<Movie> list = List<Movie>.of(movies);
  switch (sort) {
    case MovieSort.popular:
      list.sort((a, b) => b.reviewCount.compareTo(a.reviewCount));
    case MovieSort.rating:
      list.sort((a, b) => b.rating.compareTo(a.rating));
    case MovieSort.newest:
      list.sort((a, b) => b.year.compareTo(a.year));
    case MovieSort.title:
      list.sort((a, b) => a.title.compareTo(b.title));
  }
  return list;
}

/// Movies with the most active debates, for the "Trending Now" row.
List<Movie> trendingMovies(List<Movie> movies, {int count = 6}) {
  final List<Movie> list = List<Movie>.of(movies)
    ..sort((a, b) => b.debateCount.compareTo(a.debateCount));
  return list.take(count).toList();
}
