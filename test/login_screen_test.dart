import 'package:cinedeb/screens/login_screen.dart';
import 'package:cinedeb/utils/app_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_data.dart';

void main() {
  Widget buildTestApp({
    VoidCallback? onSignUpTap,
    VoidCallback? onForgotPasswordTap,
    VoidCallback? onLoginSuccess,
  }) {
    // Logging in opens Home, which needs the movie and review providers.
    return withProviders(
      MaterialApp(
        theme: AppTheme.dark,
        home: LoginScreen(
          onSignUpTap: onSignUpTap,
          onForgotPasswordTap: onForgotPasswordTap,
          onLoginSuccess: onLoginSuccess,
        ),
      ),
    );
  }

  testWidgets('LoginScreen renders key UI elements', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(buildTestApp());

    expect(find.text('CINEDEB'), findsOneWidget);
    expect(find.text('Login to CineDeb'), findsOneWidget);
    expect(find.text('Log In'), findsOneWidget);
    expect(find.text('Sign Up'), findsOneWidget);
    expect(find.text('Email Address*'), findsOneWidget);
    expect(find.text('Password*'), findsOneWidget);
    expect(find.text('Forgot Password?'), findsOneWidget);
    expect(find.text('Login'), findsOneWidget);
    expect(find.text('Create an account'), findsOneWidget);
  });

  testWidgets('LoginScreen validates empty fields and toggles password visibility', (
    WidgetTester tester,
  ) async {
    bool loggedIn = false;
    await tester.pumpWidget(
      buildTestApp(onLoginSuccess: () => loggedIn = true),
    );

    // Submitting empty form shows validation errors.
    await tester.ensureVisible(find.text('Login'));
    await tester.tap(find.text('Login'));
    await tester.pump();
    expect(find.text('Please enter your email address'), findsOneWidget);
    expect(find.text('Please enter your password'), findsOneWidget);
    expect(loggedIn, isFalse);

    // Toggle password visibility icon.
    expect(find.byIcon(Icons.visibility_outlined), findsOneWidget);
    await tester.tap(find.byIcon(Icons.visibility_outlined));
    await tester.pump();
    expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);

    // Login only accepts an email, so a user handle shows an error.
    final Finder fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), '@cinephile');
    await tester.enterText(fields.at(1), 'secretPW');
    await tester.ensureVisible(find.text('Login'));
    await tester.tap(find.text('Login'));
    await tester.pump();
    expect(find.text('Please enter a valid email address'), findsOneWidget);
    expect(loggedIn, isFalse);

    // Valid input triggers onLoginSuccess.
    await tester.enterText(fields.at(0), 'user@cinedeb.app');
    await tester.ensureVisible(find.text('Login'));
    await tester.tap(find.text('Login'));
    await tester.pump();
    expect(loggedIn, isTrue);
  });

  testWidgets('LoginScreen switches to SignUpScreen and submits to HomeScreen', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(buildTestApp());

    // Switch to Sign Up screen via SegmentedButton.
    await tester.tap(find.text('Sign Up'));
    await tester.pumpAndSettle();
    expect(find.text('Create a CineDeb Account'), findsOneWidget);

    // Switch back to Login screen via Log In segment.
    // (Sign Up also has a "Log In" link at the bottom, so take the first.)
    await tester.tap(find.text('Log In').first);
    await tester.pumpAndSettle();
    expect(find.text('Login to CineDeb'), findsOneWidget);

    // Valid login submission navigates to HomeScreen.
    final Finder fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'user@cinedeb.app');
    await tester.enterText(fields.at(1), 'secretPW');
    await tester.ensureVisible(find.text('Login'));
    await tester.tap(find.text('Login'));
    await tester.pumpAndSettle();
    expect(find.text('What are we debating today?'), findsOneWidget);
  });

  testWidgets('LoginScreen opens ForgotPasswordScreen and returns', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(buildTestApp());

    await tester.tap(find.text('Forgot Password?'));
    await tester.pumpAndSettle();
    expect(find.text('Reset Your Password'), findsOneWidget);

    // The link is below the visible part of the test screen.
    await tester.ensureVisible(find.text('Back to Log In'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Back to Log In'));
    await tester.pumpAndSettle();
    expect(find.text('Login to CineDeb'), findsOneWidget);
  });
}
