import 'package:cinedeb/main.dart' show AuthGate;
import 'package:cinedeb/models/app_user.dart';
import 'package:cinedeb/providers/auth_provider.dart';
import 'package:cinedeb/screens/home_screen.dart';
import 'package:cinedeb/screens/login_screen.dart';
import 'package:cinedeb/screens/profile_screen.dart';
import 'package:cinedeb/utils/app_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_data.dart';

class _SignedInAuthProvider extends AuthProvider {
  _SignedInAuthProvider(this._current);

  AppUser? _current;

  @override
  AppUser? get user => _current;

  @override
  bool get isInitializing => false;

  @override
  bool get isAuthenticated => _current != null;

  @override
  String? get currentUid => _current?.uid;

  @override
  String get currentHandle => _current?.handle ?? 'cinedeb_user';

  @override
  String get currentDisplayHandle => '@$currentHandle';

  @override
  Future<bool> signOut() async {
    _current = null;
    notifyListeners();
    return true;
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('After logout Login is shown and Back does not return to Home', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: _SignedInAuthProvider(testUser),
        child: withProviders(
          MaterialApp(theme: AppTheme.dark, home: const AuthGate()),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(HomeScreen), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Profile'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ProfileScreen), findsOneWidget);

    await tester.tap(find.text('Log Out'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Log Out'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(HomeScreen), findsNothing);
    expect(find.byType(ProfileScreen), findsNothing);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(HomeScreen), findsNothing);
    expect(find.byType(ProfileScreen), findsNothing);
  });
}
