# CineDeb

**Structured movie debates on your phone.** CineDeb is a Flutter app where film fans review movies and challenge each other's reviews with counter-reviews.

> CS310 Mobile Application Development – Term Project, Group 4 (2026–2027)

## Group Members

| Name | Student ID |
|------|------------|
| Ediz Karlı | 33806 |
| Muhammad Basil Khan | 33540 |
| Humayl Hafeez Soomro | 33548 |
| İzzet Balçık | 33778 |

**Repository:** https://github.com/EdizKarli/CS310-Project_Group-4

## Project Task

CineDeb is our CS310 term project. It is built in steps, and each step builds on the previous one:

| Step | What we deliver |
|------|-----------------|
| Step 1 – Proposal | The app idea, target users and core features |
| Step 2.1 – Wireframes | A wireframe for every core screen, showing the layout and how users move between screens |
| Step 2.2 – Flutter UI | The approved screens built in Flutter with working navigation |
| Step 3 – Data and core features | Firebase authentication, data from Firestore, working reviews and shared app state |
| Step 4 – Demo Video | Live Video Demonstration |
| Step 5 – Offline support, testing and release | Data that survives restarts, offline use, automated tests, bug fixes and a release APK |

### Step 3 – Data and core features

In this step the Step 2 interface becomes a working app:

- **Firebase Authentication** with email and password: sign up, log in, password reset and log out. A signed-in user stays signed in after the app is reopened.
- **Cloud Firestore** is the data source. Movies, reviews and counter-reviews are loaded through the classes in `lib/services/` and turned into model objects (`lib/models/`). No placeholder data is left in the screens.
- **Reviews work end to end**: write, edit and delete your own review, like or dislike reviews, and challenge a review with a counter-review. Everything is saved in Firestore and linked to the user's ID.
- **Shared Preferences** remembers the chosen sort order on Home and on the Reviews screen.
- **Provider** manages the shared state (signed-in user, movie list, the user's own reviews), so a change on one screen shows up on the others right away.
- Every screen that loads data shows a loading indicator, a message when there is no data and an error message when loading fails.

### Step 5 – Offline support, testing and release

In this step the app was made ready to hand over:

- **Movies offline**: Firestore's offline cache keeps the movies on the phone. Without a connection, Home shows them with a banner and the time of the last update. If nothing is saved yet, Home shows an offline message and a **Retry** button.
- **Actions offline**: saving or deleting a review stops after a short time with a clear offline message. Counter-reviews, likes and dislikes are sent later, and the app says so.
- **Review drafts**: an unfinished review is saved on the phone for each user and movie, and filled in again when Write Review opens.
- **Login and logout**: the Firestore offline copy is cleared on logout, and a signed-in user who opens the app offline stays signed in.
- **Bug fixes**: each fixed bug is recorded as a GitHub Issue with a link to its fix commit.
- **Tests**: unit and widget tests with fake services, so they need no Firebase or internet connection (see [Testing](#testing)).
- **Release**: the app is named CineDeb, has its own launcher icon and version 1.0.0, and the release APK is published as the GitHub Release **v1.0**.

## About the App

### The problem

On platforms such as IMDb or Letterboxd, reviews are isolated opinions. If you disagree with a review, the discussion happens in a messy comment section that easily drifts off topic, and replies get mixed up. There is no structured way for movie lovers to challenge or refine a specific critique.

### Our solution

CineDeb is built for structured movie discussions. Users discover films, read reviews and write **counter-reviews** directly under an existing review. To keep debates focused and comfortable to read on a phone, counter-reviews are limited to **one level**: the original critic and the counter-reviewers talk under a single review, with no endless reply chains.

### Who it is for

Film enthusiasts and casual moviegoers who want to read balanced viewpoints instead of one-sided reviews, and who enjoy healthy debates about cinema.

### Key features

- **Discover movies** – Trending Now, Hot Debates and a sortable list of all movies on the Home screen.
- **Search and filter** – search by title, year, genre or minimum rating, and filter the results by year, rating and genre.
- **Reviews** – read reviews with a 1–10 rating, like or dislike them, and sort them.
- **Counter-reviews** – challenge any review with a counter-review (up to 500 characters, with empty-input validation), one level deep.
- **Write a review** – rate a movie from 1 to 10 and write a review of up to 500 characters. You can edit your review later, and an unfinished review is saved on your phone until you post or discard it.
- **Profile** – see your stats, your reviews and your counter-reviews, edit your reviews and delete your reviews or counter-reviews.

## Screens

| # | Screen | What it does |
|---|--------|--------------|
| 1 | Login | Log in with your email and password. Links to Sign Up and Forgot Password. |
| 2 | Sign Up | Create an account with a unique handle, an email and a password (at least 6 characters). |
| 3 | Forgot Password | Ask for a password reset link by email. |
| 4 | Home / Discover | The main hub: search bar, quick-access tiles, Trending Now, Hot Debates and All Movies. |
| 5 | Search Results | Movies that match a search, with Year, Rating and Genre filters and a sort option. |
| 6 | Movie Detail | Poster, year, genres, average rating, summary and the top reviews of one movie. Like, dislike or challenge the top reviews, and write, edit or delete your own review. |
| 7 | Reviews | All reviews of a movie, with a sort option (remembered after restart) and Like, Dislike, Counter Reviews and Challenge buttons. |
| 8 | Counter Reviews | The original review at the top and all of its counter-reviews below it. |
| 9 | Write Review | A form to write a new review or edit your own: a 1–10 rating, the review text (up to 500 characters), inline errors and a confirmation dialog. Restores an unfinished review and asks before discarding it. |
| 10 | Profile | Your stats, your reviews (with Edit and Delete), your counter-reviews (with Delete), and Log Out. |

### Navigation flow

1. When the app opens, a signed-in user goes straight to **Home**. Everyone else sees **Login**, and new users go to **Sign Up**.
2. After logging in or signing up, the user lands on **Home**.
3. From Home, the user searches for a movie (→ **Search Results**) or taps a movie (→ **Movie Detail**).
4. On Movie Detail, the user reads the top reviews, opens all **Reviews**, or taps **Write a Review** (or edits their own review).
5. Any review can be challenged from **Movie Detail**, **Reviews** or **Counter Reviews**.
6. The bottom bar switches between **Home** and **Profile**. **Log Out** on Profile goes back to Login, and the back button cannot reopen the app's screens.

## Getting Started

### Requirements

| Tool | Version we use |
|------|----------------|
| Flutter | **3.50.4** (stable channel) |
| Dart | 3.14.4 (comes with Flutter) |
| Android SDK | API 36 (installed with Android Studio) |
| Android build tools | Gradle 9.5.0, Android Gradle Plugin 9.3.1, Kotlin 2.4.20 (already set in the project, nothing to install) |
| Emulator | Pixel 7 and Pixel 9a, Android API 36 |

Check your setup with:

```bash
flutter --version
flutter doctor
```

### Install the APK

The easiest way to try the app is the release APK:

1. Open the [v1.0 release](https://github.com/EdizKarli/CS310-Project_Group-4/releases/tag/v1.0) and download `app-release.apk`.
2. Install it:
   - **On an emulator:** drag the file onto the emulator window, or run `adb install app-release.apk`.
   - **On a phone:** open the file and allow installing apps from this source when Android asks.
3. Open **CineDeb** and log in with the test account given in our submission PDF, or create a new account.

> The APK is signed with the default debug key, so Android may warn that the app is from an unknown developer. Choose to install it anyway.

### Run the app

1. Clone the repository and open the folder:
   ```bash
   git clone https://github.com/EdizKarli/CS310-Project_Group-4.git
   cd CS310-Project_Group-4
   ```
2. Install the packages:
   ```bash
   flutter pub get
   ```
3. Start an Android emulator, either from Android Studio (**Device Manager → ▶**) or from the terminal:
   ```bash
   flutter emulators                         # list your emulators
   flutter emulators --launch <emulator_id>  # e.g. Pixel_7
   ```
4. Run the app:
   ```bash
   flutter run
   ```

> The project is set up for **Android** and was tested on an Android emulator. iOS is not configured for Firebase, so please use Android.

### Firebase setup

The app is already connected to our Firebase project, so **no extra setup is needed**: `android/app/google-services.json` and `lib/firebase_options.dart` are in the repository, and `flutter pub get` installs the Firebase packages. The emulator needs an internet connection.

The app uses Firebase Authentication (email and password) and these Cloud Firestore collections:

| Collection | What it stores |
|------------|----------------|
| `users` | One profile per user (`users/{uid}`): user handle (plus a lower-case copy, used to keep handles unique), email and join date |
| `movies` | The movies with title, year, genres, poster URL, summary and the review / rating / debate counts |
| `reviews` | One review per user per movie (ID `movieId_uid`): rating, text, likes and dislikes |
| `counterReviews` | Counter-reviews, linked to the review they challenge and to their author's ID |

The movies were added to Firestore by us, so nothing needs to be seeded to run the app. `lib/seed_movies.dart` was only used once to add them. It only works on a new, empty Firebase project whose security rules still allow writes, because our current rules do not let the app create movies.

### Logging in

Create an account on **Sign Up** with an email, a user handle and a password (at least 6 characters), or log in with the test account given in our submission PDF. Wrong passwords, emails that are already in use and weak passwords show an error message. You stay logged in after closing the app; **Log Out** is on the Profile screen.

## Data Stored on the Phone

Reviews, movies and accounts live in Firebase. The app also keeps some data on the phone:

| What | Saved with | When it is removed |
|------|------------|--------------------|
| Unfinished review (rating and text), separate for each user and movie | Shared Preferences (`DraftService`) | When the review is posted or discarded |
| Sort order of Home and Reviews, shared by everyone who uses the phone | Shared Preferences (`SettingsService`) | Kept, and replaced when a new order is picked |
| Time of the last online movie update, for each user | Shared Preferences (`MovieService`) | Kept, and replaced by the next update |
| Copy of the data loaded from Firestore, such as movies and reviews | Firestore's offline cache | On logout |
| The login session | Firebase Authentication | On logout |

- The app never saves passwords on the phone.
- A draft is saved after every change, so it is still there if the app is closed. Write Review fills it in again and shows a message.
- Drafts stay on the phone after logout, but only the user who wrote them can see them in the app.
- If a saved draft is missing or damaged, the form opens empty.
- Uninstalling the app or clearing its data in the Android settings removes everything in the table.

### Offline behavior & counter-review rules

- **Movies offline**: Without a connection, Home, Search and Movie Detail show the movies that were loaded last time. Home has a banner that says the phone is offline and when the movies were last updated.
- **Back online**: `MovieProvider` keeps listening to Firestore, so new data arrives by itself and the banner goes away. No manual refresh is needed.
- **Nothing saved yet**: If the phone is offline and no movies are saved, Home says so and shows a **Retry** button instead of "No movies yet".
- **Counter-review form (`ChallengeSheet`)**: Limited to **500 characters** with a character counter; submitting an empty or whitespace-only counter-review shows an inline validation error.
- **Saving or deleting reviews offline**: Uses a Firestore transaction (to keep movie review counts and averages consistent) with a 5-second timeout, showing `"You are offline. Please check your connection and try again."` instead of loading forever. Any unfinished review remains saved in your local draft.
- **Posting counter-reviews, likes, and dislikes offline**: Writes update Firestore's local cache immediately and sync automatically when the connection returns. After a short wait (`1.5s`), the app shows `"Will be sent when you are back online"` instead of asking you to retry (preventing duplicate counter-reviews).

## Testing

Unit and widget tests are in the `test/` folder. They use fake services and fake storage, so they need no emulator, internet connection or Firebase account. Run these commands in the project folder, after `flutter pub get`:

```bash
flutter test                               # run all tests
flutter test test/draft_service_test.dart  # run one test file
flutter analyze                            # check the code for problems
```

| Type | Files | What they check |
|------|-------|-----------------|
| Unit tests | `models_test.dart`, `providers_test.dart`, `draft_service_test.dart`, `auth_provider_test.dart`, `review_service_test.dart` | Model parsing, shared app state, the offline state of the movies, saving/restoring drafts, auth session fallback, and offline write timeouts/queuing |
| Widget tests | The other `*_test.dart` files (including `challenge_sheet_test.dart`) | Layout on different phone sizes, navigation, the offline banner and Retry on Home, form validation, counter-review limits, offline queued feedback, and drafts/Back on Write Review |

`flutter test` should end with "All tests passed!", and `flutter analyze` should report "No issues found!".

### Remaining known bugs & limitations

- **Android only**: Firebase configuration (`google-services.json`, `firebase_options.dart`) is set up for Android; iOS is not configured.
- **Transactional writes require a connection**: Posting, editing, or deleting a primary review (and deleting a counter-review) cannot complete offline because Firestore transactions require server acknowledgement; the app times out after 5 seconds with an offline message.
- **Posters offline**: Movie posters are loaded from the internet. Posters already shown in the current session may still appear, but after the app is restarted without a connection the posters do not load.

## Troubleshooting

| Problem | Fix |
|---------|-----|
| The emulator stays on a black screen or shows as `offline` | Cold boot it: Android Studio → Device Manager → ⋮ → **Cold Boot Now**, or run `<Android SDK>/emulator/emulator -avd <name> -no-snapshot-load`. |
| The first launch shows the Flutter logo for a while | This is normal for a debug build. The first start can take 10–20 seconds. |
| `flutter run` says no device is connected | Start the emulator first and check that it appears in `flutter devices`. |
| Packages are missing or out of date | Run `flutter clean` and then `flutter pub get`. |

## Project Structure

```
lib/
├── main.dart              # App entry point – starts Firebase, creates the providers and opens Login or Home
├── firebase_options.dart  # Firebase settings for the Android app
├── seed_movies.dart       # Run once to add the demo movies to an empty Firebase project
├── models/                # Data classes (Movie, Review, CounterReview, AppUser) with fromMap/toMap and fromJson/toJson
├── providers/             # Shared app state with Provider (auth, movies, the user's own reviews)
├── screens/               # One file per screen, e.g. home_screen.dart
├── services/              # Firestore, Firebase Auth and Shared Preferences access (no widget talks to them directly)
├── utils/                 # Shared design files (app_colors, app_styles, app_theme) and text_utils.dart for "1 Review" / "2 Reviews"
└── widgets/               # Reusable widgets: movie cards, review buttons, chips, bottom navigation
test/                      # Unit and widget tests (with fake services)
```

### Design rules

- **Shared styles only:** colors come from `AppColors`, text styles from `AppText`, and spacing and corner radius from `AppSpacing` and `AppRadius`, so every screen looks the same.
- **Dark theme with a red accent**, defined once in `AppTheme.dark`.
- **Reusable widgets** live in `lib/widgets/` instead of copying UI code between screens.

### State management

Shared app state is managed with **Provider**. All providers are created once in `main.dart`, above `MaterialApp`, so every screen reads the same objects:

| Provider | Holds | Used by |
|----------|-------|---------|
| `AuthProvider` | The signed-in user, login / sign-up / logout and their errors | AuthGate, Login, Sign Up, Forgot Password, Profile |
| `MovieProvider` | The movie list from Firestore, with loading, error and offline state | Home, Search Results, Movie Detail |
| `UserReviewsProvider` | The signed-in user's own reviews and counter-reviews, and their like total | Profile |
| `ReviewService` | Firestore access for reviews and counter-reviews | Movie Detail, Reviews, Counter Reviews, Write Review, Profile, Home (Hot Debates) |

- `MovieProvider` and `UserReviewsProvider` are `ChangeNotifierProxyProvider`s that depend on `AuthProvider`. When the user logs in they start listening to Firestore; on logout their lists are cleared, so the next user never sees the previous user's data.
- The lists listen to Firestore snapshots, so a change made on one screen (for example a new review) shows up on every other screen right away, without a manual refresh.
- Every screen that loads data shows a spinner while loading, a message when there is no data and an error message when loading fails.
- `setState` is only used for state that belongs to one screen, such as the selected tab, a filter or a form field.
- The sort order on Home and on Reviews is saved with Shared Preferences (`SettingsService`) and restored when the app is reopened.

### How we work

Each screen or feature is built on its own branch and merged into `main` through a pull request that a teammate reviews.
