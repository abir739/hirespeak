# Running and setting up HireSpeak

## Running it

Requires Flutter 3.41.

```bash
flutter pub get
flutter run -d chrome        # web, local-only
flutter run -d <android-id>  # Android, with optional sign-in and sync
flutter test
```

After changing the database schema in `lib/data/local/app_database.dart`:

```bash
dart run build_runner build --delete-conflicting-outputs
```

## Firebase

The Android app uses the Firebase project in `android/app/google-services.json`. Security rules are in [`firestore.rules`](../firestore.rules): each user can only read and write their own documents. To deploy them:

```bash
firebase deploy --only firestore:rules
```

Redeploy them whenever `firestore.rules` changes: for example, sessions with speaking metrics are rejected by older rules, and sync then shows an error until the new rules are live.

To enable Firebase on the web build, run `flutterfire configure` for the web platform and initialize Firebase with the generated options. Until then, the web build keeps its data in the browser and has no AI features.

## AI features (Gemini)

The AI coach and the questions for a job offer need **Firebase AI Logic** with the **Gemini Developer API** enabled in the Firebase console (AI Logic > Get started). It works on the Spark plan; don't link a billing account, or usage becomes paid. To use other models, build with `--dart-define=COACH_MODELS=model-a,model-b`.

Firebase also requires **App Check** for every AI Logic call. Its Android production provider (Play Integrity) is set up through the Google Play Console, which has a fee, so HireSpeak uses the App Check debug provider as a list of allowed devices instead:

1. Create `app_check.local.json` at the project root (git ignores it) with a random UUID:
   ```json
   { "APP_CHECK_DEBUG_TOKEN": "<a random UUID>" }
   ```
2. In the Firebase console, open App Check > Apps, then the Android app's menu > Manage debug tokens, and add the same value.
3. Build or run with the file: `flutter run --dart-define-from-file=app_check.local.json`.

A build made without the file works fully, except that the AI features say they aren't available. Never publish an APK built with the file, since the token can be read from it; if a token leaks, delete it in the console and make a new one.

## Personal questions

In the **Library** screen, use **Import my questions** to load a JSON file in the same format as `assets/questions/en.json`. Every id must start with `me_`:

```json
{
  "questions": [
    {
      "id": "me_en_about_you",
      "language": "en",
      "category": "hr",
      "text": "Tell me about yourself.",
      "intent": "A clear 60-second story linked to the role.",
      "modelAnswer": "I'm a mobile engineer with ...",
      "keywords": ["mobile engineer", "ownership"],
      "tags": ["intro"],
      "difficulty": 1
    }
  ]
}
```

`category` is one of `hr`, `behavioural`, `technical` or `cv`, and `language` is `en` or `fr`. Keep this file outside the repository. Importing the same id again replaces the question, and **Remove my questions** deletes them on every device.
