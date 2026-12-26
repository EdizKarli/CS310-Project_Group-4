import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/movie.dart';

/// A movie list from Firestore and where it came from.
class MovieListUpdate {
  const MovieListUpdate({
    required this.movies,
    this.fromCache = false,
    this.lastUpdated,
  });

  final List<Movie> movies;

  /// True when the list is the offline copy saved on the phone.
  final bool fromCache;

  /// When the list was last loaded from the server.
  final DateTime? lastUpdated;
}

/// Reads the movies from Firestore and turns them into [Movie] objects.
class MovieService {
  MovieService({FirebaseFirestore? firestore}) : _customDb = firestore;

  final FirebaseFirestore? _customDb;

  // Looked up on first use, so creating a MovieService never needs Firebase
  // (the tests use a fake one instead).
  FirebaseFirestore get _db => _customDb ?? FirebaseFirestore.instance;

  /// Every movie. A new list is sent whenever one of them changes, and when
  /// the list switches between the offline copy and the server.
  Stream<MovieListUpdate> watchMovies(String uid) {
    return _db
        .collection('movies')
        .snapshots(includeMetadataChanges: true)
        .asyncMap((QuerySnapshot<Map<String, dynamic>> snapshot) async {
          final bool fromCache = snapshot.metadata.isFromCache;
          if (!fromCache) await _saveLastUpdated(uid);
          return MovieListUpdate(
            movies: snapshot.docs
                .map(
                  (QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
                      Movie.fromMap(doc.id, doc.data()),
                )
                .toList(),
            fromCache: fromCache,
            lastUpdated: await _loadLastUpdated(uid),
          );
        });
  }

  Future<Movie?> getMovie(String movieId) async {
    final DocumentSnapshot<Map<String, dynamic>> doc =
        await _db.collection('movies').doc(movieId).get();
    final Map<String, dynamic>? data = doc.data();
    return data == null ? null : Movie.fromMap(doc.id, data);
  }

  // The time of the last online update is saved for each user, so it can
  // still be shown after a restart without a connection.
  Future<void> _saveLastUpdated(String uid) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setInt(
        'movies_updated_$uid',
        DateTime.now().millisecondsSinceEpoch,
      );
    } catch (_) {}
  }

  Future<DateTime?> _loadLastUpdated(String uid) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final int? millis = prefs.getInt('movies_updated_$uid');
      return millis == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(millis);
    } catch (_) {
      return null;
    }
  }
}
