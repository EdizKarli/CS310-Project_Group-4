import 'package:cinedeb/models/movie.dart';
import 'package:cinedeb/models/review.dart';
import 'package:cinedeb/screens/write_review_screen.dart';
import 'package:cinedeb/utils/app_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_data.dart';

void main() {
  // Inception
  final Movie movie = testMovies.first;

  const String validText = 'A clever movie with great music and visuals.';

  // The Write Review screen is opened from a button, like on Movie Detail,
  // so the test can check what it returns when it closes.
  Review? result;
  bool closed = false;

  // The fake service the screen saves to; it records every write.
  late FakeReviewService service;

  // Drafts are saved with Shared Preferences; every test starts with none.
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  Widget buildTestApp({Review? editing}) {
    result = null;
    closed = false;
    service = FakeReviewService();
    return withProviders(
      signedInAs: testUser,
      reviewService: service,
      MaterialApp(
        theme: AppTheme.dark,
        home: Builder(
          builder: (BuildContext context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  result = await Navigator.push<Review>(
                    context,
                    MaterialPageRoute<Review>(
                      builder: (_) => WriteReviewScreen(
                        movie: movie,
                        existingReview: editing,
                      ),
                    ),
                  );
                  closed = true;
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void setScreenSize(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  Future<void> openScreen(
    WidgetTester tester, {
    Size? size,
    Review? editing,
  }) async {
    setScreenSize(tester, size ?? const Size(412, 915));
    await tester.pumpWidget(buildTestApp(editing: editing));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  // The form is a lazy list, so on small screens the buttons are not built
  // until the form is scrolled down to them.
  Future<void> scrollToButton(WidgetTester tester, String label) async {
    await tester.scrollUntilVisible(
      find.text(label),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapButton(WidgetTester tester, String label) async {
    await scrollToButton(tester, label);
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  testWidgets('WriteReviewScreen shows the movie, both fields and buttons', (
    WidgetTester tester,
  ) async {
    await openScreen(tester);

    expect(find.text('Write a Review'), findsOneWidget);
    expect(find.text('Inception'), findsWidgets); // app bar and summary row
    expect(find.text('Your Rating*'), findsOneWidget);
    expect(find.text('Your Review*'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('10'), findsOneWidget);
    expect(find.text('Tap a number to rate the movie.'), findsOneWidget);
    expect(find.text('Post Review'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
  });

  testWidgets('Empty form shows an error under each field', (
    WidgetTester tester,
  ) async {
    await openScreen(tester);

    await tapButton(tester, 'Post Review');

    expect(find.text('Please select a rating from 1 to 10.'), findsOneWidget);
    expect(find.text('Please write your review.'), findsOneWidget);
    expect(find.text('Review Posted!'), findsNothing);
  });

  testWidgets('Errors update while the user fixes the form', (
    WidgetTester tester,
  ) async {
    await openScreen(tester);
    await tapButton(tester, 'Post Review');

    await tester.tap(find.text('7'));
    await tester.pump();
    expect(find.text('Please select a rating from 1 to 10.'), findsNothing);
    expect(find.text('Selected: 7/10 · Good'), findsOneWidget);

    // The old error fades out, so wait for the animation to finish.
    await tester.enterText(find.byType(TextFormField), validText);
    await tester.pumpAndSettle();
    expect(find.text('Please write your review.'), findsNothing);
  });

  testWidgets('Valid form shows the dialog and returns the new review', (
    WidgetTester tester,
  ) async {
    await openScreen(tester);

    await tester.tap(find.text('8'));
    await tester.enterText(find.byType(TextFormField), validText);
    await tapButton(tester, 'Post Review');

    expect(find.text('Review Posted!'), findsOneWidget);
    expect(
      find.text('Your 8/10 review for Inception has been posted.'),
      findsOneWidget,
    );

    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(find.byType(WriteReviewScreen), findsNothing);
    expect(closed, isTrue);
    expect(result, isNotNull);
    expect(result!.rating, 8);
    expect(result!.text, validText);
    // The review belongs to the signed-in user and the reviewed movie.
    expect(result!.username, 'username02');
    expect(result!.userId, 'u2');
    expect(result!.movieId, 'inception');
    expect(result!.movieTitle, 'Inception');
    expect(result!.id, 'inception_u2');
    // It was saved before the dialog was shown.
    expect(service.writes, <String>['save inception_u2']);
  });

  testWidgets('Shows an error and stays open when saving fails', (
    WidgetTester tester,
  ) async {
    await openScreen(tester);
    service.failWrites = true;

    await tester.tap(find.text('8'));
    await tester.enterText(find.byType(TextFormField), validText);
    await tapButton(tester, 'Post Review');

    expect(find.text('Could not save. Please try again.'), findsOneWidget);
    expect(find.text('Review Posted!'), findsNothing);
    expect(find.byType(WriteReviewScreen), findsOneWidget);
    expect(closed, isFalse);
  });

  testWidgets('Editing opens the form filled in and saves the changes', (
    WidgetTester tester,
  ) async {
    // username02's review of Inception: 4/10.
    final Review own = testReviews[1];
    await openScreen(tester, editing: own);

    expect(find.text('Edit Your Review'), findsOneWidget);
    expect(find.text('Selected: 4/10 · Bad'), findsOneWidget);
    expect(find.text(own.text), findsOneWidget);
    expect(find.text('Save Changes'), findsOneWidget);

    await tester.tap(find.text('9'));
    await tapButton(tester, 'Save Changes');

    expect(find.text('Review Updated!'), findsOneWidget);
    expect(
      find.text('Your review for Inception has been updated.'),
      findsOneWidget,
    );
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(result!.id, 'inception_u2');
    expect(result!.rating, 9);
    expect(result!.text, own.text);
    expect(service.writes, <String>['save inception_u2']);
  });

  testWidgets('Cancel asks before discarding a started review', (
    WidgetTester tester,
  ) async {
    await openScreen(tester);
    await tester.tap(find.text('5'));
    await tester.pump();

    await tapButton(tester, 'Cancel');
    expect(find.text('Discard review?'), findsOneWidget);

    // "Keep Writing" stays on the form.
    await tester.tap(find.text('Keep Writing'));
    await tester.pumpAndSettle();
    expect(find.byType(WriteReviewScreen), findsOneWidget);

    await tapButton(tester, 'Cancel');
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.byType(WriteReviewScreen), findsNothing);
    expect(closed, isTrue);
    expect(result, isNull);
  });

  testWidgets('Cancel closes right away when nothing was entered', (
    WidgetTester tester,
  ) async {
    await openScreen(tester);

    await tapButton(tester, 'Cancel');
    expect(find.text('Discard review?'), findsNothing);
    expect(find.byType(WriteReviewScreen), findsNothing);
  });

  // Presses the phone's Back button.
  Future<void> pressBack(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  testWidgets('Back asks before discarding a started review', (
    WidgetTester tester,
  ) async {
    await openScreen(tester);
    await tester.tap(find.text('8'));
    await tester.enterText(find.byType(TextFormField), validText);
    await tester.pumpAndSettle();

    await pressBack(tester);
    expect(find.text('Discard review?'), findsOneWidget);
    expect(find.byType(WriteReviewScreen), findsOneWidget);

    // "Keep Writing" stays on the form with everything still filled in.
    await tester.tap(find.text('Keep Writing'));
    await tester.pumpAndSettle();
    expect(find.text('Discard review?'), findsNothing);
    expect(find.text('Selected: 8/10 · Good'), findsOneWidget);
    expect(find.text(validText), findsOneWidget);

    await pressBack(tester);
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.byType(WriteReviewScreen), findsNothing);
    expect(result, isNull);
    expect(service.writes, isEmpty);

    // The draft was deleted too, so the form is empty the next time.
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text(validText), findsNothing);
    expect(find.text('Tap a number to rate the movie.'), findsOneWidget);
  });

  testWidgets('Back closes right away when nothing was entered', (
    WidgetTester tester,
  ) async {
    await openScreen(tester);

    await pressBack(tester);
    expect(find.text('Discard review?'), findsNothing);
    expect(find.byType(WriteReviewScreen), findsNothing);
  });

  testWidgets('An unfinished review is restored until it is posted', (
    WidgetTester tester,
  ) async {
    const String message = 'Your unfinished review was restored.';

    // Removes the whole app and starts it again.
    Future<void> restartApp() async {
      await tester.pumpWidget(const SizedBox());
      await openScreen(tester);
    }

    await openScreen(tester);
    expect(find.text(message), findsNothing);
    await tester.tap(find.text('8'));
    await tester.enterText(find.byType(TextFormField), validText);
    await tester.pumpAndSettle();

    await restartApp();
    expect(find.text(message), findsOneWidget);
    expect(find.text('Selected: 8/10 · Good'), findsOneWidget);
    expect(find.text(validText), findsOneWidget);

    await tapButton(tester, 'Post Review');
    expect(find.text('Review Posted!'), findsOneWidget);

    await restartApp();
    expect(find.text(message), findsNothing);
    expect(find.text(validText), findsNothing);
  });

  // Small, medium and large phones in portrait mode.
  const List<Size> phoneSizes = <Size>[
    Size(320, 568),
    Size(360, 640),
    Size(430, 932),
  ];

  for (final Size size in phoneSizes) {
    testWidgets('WriteReviewScreen has no overflow on a ${size.width.toInt()}x'
        '${size.height.toInt()} screen', (WidgetTester tester) async {
      await openScreen(tester, size: size);

      // Show the errors too, since they make the form taller.
      await tapButton(tester, 'Post Review');
      expect(
        find.text('Please write your review.', skipOffstage: false),
        findsOneWidget,
      );
      await scrollToButton(tester, 'Cancel');

      expect(find.text('Cancel'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
