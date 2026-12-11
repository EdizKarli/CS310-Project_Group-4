import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/movie.dart';
import '../services/movie_service.dart';

/// The movie list shared by the whole app.
///
/// Home, Search Results and Movie Detail all read the same list from here.
/// The list listens to Firestore, so when a movie changes (for example its
/// review count after a new review) every screen shows the new values without
/// a manual refresh.
///
/// It is created in `main.dart` with a ChangeNotifierProxyProvider, which
/// calls [updateUser] whenever the signed-in user changes.
class MovieProvider extends ChangeNotifier {
  MovieProvider({MovieService? movieService})
      : _service = movieService ?? MovieService();

  final MovieService _service;
  StreamSubscription<List<Movie>>? _subscription;
  bool _disposed = false;

  bool _hasUserInfo = false;
  String? _uid;

  List<Movie> _movies = const <Movie>[];
  bool _isLoading = true;
  String? _errorMessage;

  /// Every movie, in the order Firestore sent them.
  List<Movie> get movies => _movies;

  /// True until the first list arrives.
  bool get isLoading => _isLoading;

  /// Set when the movies could not be loaded.
  String? get errorMessage => _errorMessage;
  bool get hasError => _errorMessage != null;

  /// True when loading finished and there are no movies.
  bool get isEmpty => !_isLoading && !hasError && _movies.isEmpty;

  /// The latest version of the movie with [id], or null if it is not loaded.
  Movie? movieById(String id) {
    for (final Movie movie in _movies) {
      if (movie.id == id) return movie;
    }
    return null;
  }

  /// Starts loading for the signed-in user [uid].
  ///
  /// Firestore only lets signed-in users read the movies, so signing out stops
  /// the listener and clears the list, and signing in starts it again.
  void updateUser(String? uid) {
    if (_hasUserInfo && uid == _uid) return;
    _hasUserInfo = true;
    _uid = uid;
    _listen();
  }

  /// Loads the movies again, for example after an error.
  void retry() {
    if (_uid != null) _listen();
  }

  void _listen() {
    _subscription?.cancel();
    _subscription = null;
    _movies = const <Movie>[];
    _errorMessage = null;

    if (_uid == null) {
      _isLoading = false;
      _notify();
      return;
    }

    _isLoading = true;
    _notify();
    _subscription = _service.watchMovies().listen(
      (List<Movie> movies) {
        _movies = List<Movie>.unmodifiable(movies);
        _isLoading = false;
        _errorMessage = null;
        _notify();
      },
      onError: (Object error) {
        _isLoading = false;
        _errorMessage = 'Could not load movies. Please try again later.';
        _notify();
      },
    );
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _subscription?.cancel();
    super.dispose();
  }
}
