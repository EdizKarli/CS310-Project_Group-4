import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import 'firebase_options.dart';
import 'providers/auth_provider.dart';
import 'providers/movie_provider.dart';
import 'providers/user_reviews_provider.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'services/review_service.dart';
import 'utils/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const CineDebApp());
}

class CineDebApp extends StatelessWidget {
  const CineDebApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: <SingleChildWidget>[
        ChangeNotifierProvider<AuthProvider>(
          create: (_) => AuthProvider(),
        ),
        Provider<ReviewService>(
          create: (_) => ReviewService(),
        ),
        // The movie list, shared by Home, Search Results and Movie Detail.
        // It is reloaded when the signed-in user changes.
        ChangeNotifierProxyProvider<AuthProvider, MovieProvider>(
          create: (_) => MovieProvider(),
          update: (_, AuthProvider auth, MovieProvider? movies) =>
              movies!..updateUser(auth.currentUid),
        ),
        // The signed-in user's own reviews and counter-reviews (Profile).
        // Cleared on logout and loaded again for the next user.
        ChangeNotifierProxyProvider<AuthProvider, UserReviewsProvider>(
          create: (BuildContext context) => UserReviewsProvider(
            reviewService: context.read<ReviewService>(),
          ),
          update: (_, AuthProvider auth, UserReviewsProvider? mine) =>
              mine!..updateUser(auth.currentUid),
        ),
      ],
      child: MaterialApp(
        title: 'CineDeb',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark,
        home: const AuthGate(),
      ),
    );
  }
}

/// Root gate that keeps signed-in users logged in across app restarts and
/// protects authenticated screens when signed out.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final AuthProvider auth = context.watch<AuthProvider>();

    // Wait for Firebase Auth to resolve any cached session from a previous run.
    if (auth.isInitializing) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    // Signed-in users go straight to Home while AuthGate stays as the root
    // route (`route.isFirst`) for bottom-nav and logout navigation.
    if (auth.isAuthenticated) {
      return HomeScreen(username: auth.currentHandle);
    }

    return const LoginScreen();
  }
}
