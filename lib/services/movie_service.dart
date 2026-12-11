import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/movie.dart';

class MovieService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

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
