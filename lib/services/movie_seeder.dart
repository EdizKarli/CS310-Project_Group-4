import 'package:cloud_firestore/cloud_firestore.dart';

class MovieSeeder {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Future<String> seed() async {
    try {
      final CollectionReference<Map<String, dynamic>> movies =
          _db.collection('movies');

      final QuerySnapshot<Map<String, dynamic>> existing =
          await movies.limit(1).get();
      if (existing.docs.isNotEmpty) {
        return 'The movies collection already has data.\nNothing was added.';
      }

      final WriteBatch batch = _db.batch();
      for (final Map<String, dynamic> movie in _movies) {
        final Map<String, dynamic> data = Map<String, dynamic>.of(movie);
        final String id = data.remove('id') as String;
        batch.set(movies.doc(id), <String, dynamic>{
          ...data,
          'reviewCount': 0,
          'ratingTotal': 0,
          'debateCount': 0,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
      await batch.commit();

      return '${_movies.length} movies were added to Firestore.';
    } on FirebaseException catch (e) {
      return 'Could not add the movies.\n${e.code}\n${e.message ?? ''}';
    } catch (e) {
      return 'Could not add the movies.\n$e';
    }
  }

  static const List<Map<String, dynamic>> _movies = <Map<String, dynamic>>[
    {
      'id': 'inception',
      'title': 'Inception',
      'year': 2010,
      'genres': ['Sci-Fi', 'Action'],
      'summary':
          'A thief who enters people\'s dreams is given one last job: planting an idea instead of stealing one.',
      'posterUrl':
          'https://m.media-amazon.com/images/M/MV5BMjAxMzY3NjcxNF5BMl5BanBnXkFtZTcwNTI5OTM0Mw@@._V1_FMjpg_UX1000_.jpg',
    },
    {
      'id': 'parasite',
      'title': 'Parasite',
      'year': 2019,
      'genres': ['Thriller', 'Drama'],
      'summary':
          'A poor family slowly works its way into the home of a rich family, until a hidden secret changes everything.',
      'posterUrl':
          'https://m.media-amazon.com/images/M/MV5BYjk1Y2U4MjQtY2ZiNS00OWQyLWI3MmYtZWUwNmRjYWRiNWNhXkEyXkFqcGc@._V1_.jpg',
    },
    {
      'id': 'whiplash',
      'title': 'Whiplash',
      'year': 2014,
      'genres': ['Drama', 'Music'],
      'summary':
          'A young jazz drummer pushes himself to the limit under a teacher who will do anything to find greatness.',
      'posterUrl':
          'https://upload.wikimedia.org/wikipedia/tr/7/7e/Whiplash_%28film%2C_2014%29.jpg',
    },
    {
      'id': 'the-dark-knight',
      'title': 'The Dark Knight',
      'year': 2008,
      'genres': ['Action', 'Crime'],
      'summary':
          'Batman faces the Joker, a criminal who wants to prove that anyone can be pushed into chaos.',
      'posterUrl':
          'https://m.media-amazon.com/images/M/MV5BMTMxNTMwODM0NF5BMl5BanBnXkFtZTcwODAyMTk2Mw@@._V1_FMjpg_UX1000_.jpg'
    },
    {
      'id': 'interstellar',
      'title': 'Interstellar',
      'year': 2014,
      'genres': ['Sci-Fi', 'Drama'],
      'summary':
          'A former pilot leaves his family to travel through a wormhole and find a new home for humanity.',
      'posterUrl':
          'https://m.media-amazon.com/images/M/MV5BYzdjMDAxZGItMjI2My00ODA1LTlkNzItOWFjMDU5ZDJlYWY3XkEyXkFqcGc@._V1_.jpg'
    },
    {
      'id': 'pulp-fiction',
      'title': 'Pulp Fiction',
      'year': 1994,
      'genres': ['Crime', 'Drama'],
      'summary':
          'Several stories about criminals in Los Angeles cross each other in surprising and violent ways.',
      'posterUrl':
          'https://m.media-amazon.com/images/M/MV5BYTViYTE3ZGQtNDBlMC00ZTAyLTkyODMtZGRiZDg0MjA2YThkXkEyXkFqcGc@._V1_.jpg'
    },
    {
      'id': 'the-shawshank-redemption',
      'title': 'The Shawshank Redemption',
      'year': 1994,
      'genres': ['Drama'],
      'summary':
          'A banker sent to prison for a crime he says he did not commit holds on to hope over many years.',
      'posterUrl':
          'https://m.media-amazon.com/images/M/MV5BMDAyY2FhYjctNDc5OS00MDNlLThiMGUtY2UxYWVkNGY2ZjljXkEyXkFqcGc@._V1_FMjpg_UX1000_.jpg'
    },
    {
      'id': 'the-godfather',
      'title': 'The Godfather',
      'year': 1972,
      'genres': ['Crime', 'Drama'],
      'summary':
          'The head of a powerful crime family slowly hands control to his son, who never wanted that life.',
      'posterUrl':
          'https://m.media-amazon.com/images/M/MV5BNGEwYjgwOGQtYjg5ZS00Njc1LTk2ZGEtM2QwZWQ2NjdhZTE5XkEyXkFqcGc@._V1_.jpg'
    },
    {
      'id': 'fight-club',
      'title': 'Fight Club',
      'year': 1999,
      'genres': ['Drama', 'Thriller'],
      'summary':
          'A tired office worker starts an underground fight club that grows into something much darker.',
      'posterUrl':
          'https://m.media-amazon.com/images/M/MV5BOTgyOGQ1NDItNGU3Ny00MjU3LTg2YWEtNmEyYjBiMjI1Y2M5XkEyXkFqcGc@._V1_FMjpg_UX1000_.jpg'
    },
    {
      'id': 'forrest-gump',
      'title': 'Forrest Gump',
      'year': 1994,
      'genres': ['Drama', 'Romance'],
      'summary':
          'A kind and simple man finds himself at the center of many big moments in American history.',
      'posterUrl':
          'https://m.media-amazon.com/images/M/MV5BNDYwNzVjMTItZmU5YS00YjQ5LTljYjgtMjY2NDVmYWMyNWFmXkEyXkFqcGc@._V1_FMjpg_UX1000_.jpg'
    },
  ];
}
