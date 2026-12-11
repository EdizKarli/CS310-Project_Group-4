import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/movie.dart';

/// Reads the movies from Firestore and turns them into [Movie] objects.
class MovieService {
  MovieService({FirebaseFirestore? firestore}) : _customDb = firestore;

  final FirebaseFirestore? _customDb;

  // Looked up on first use, so creating a MovieService never needs Firebase
  // (the tests use a fake one instead).
  FirebaseFirestore get _db => _customDb ?? FirebaseFirestore.instance;

  /// Every movie. A new list is sent whenever one of them changes.
  Stream<List<Movie>> watchMovies() {
    return _db.collection('movies').snapshots().map(
          (QuerySnapshot<Map<String, dynamic>> snapshot) => snapshot.docs
              .map(
                (QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
                    Movie.fromMap(doc.id, doc.data()),
              )
              .toList(),
        );
  }

  Future<Movie?> getMovie(String movieId) async {
    final DocumentSnapshot<Map<String, dynamic>> doc =
        await _db.collection('movies').doc(movieId).get();
    final Map<String, dynamic>? data = doc.data();
    return data == null ? null : Movie.fromMap(doc.id, data);
  }
}
