# HireSpeak

**Practise job interviews out loud, in English and French.**

HireSpeak is a personal Flutter app for rehearsing interview questions in a second or third language. You answer out loud, the app transcribes what you said, and you compare it with a model answer. Over time it tracks what you practised and where you are weak.

It is built for one person, runs on **Android and the web**, and uses **free services only**.

> Status: early development. Milestone 1 (foundations) is done. See the [roadmap](docs/ROADMAP.md) for what comes next.

---

## What works today

- **Bilingual question bank**: 25 English and 21 French questions across HR, behavioural, technical and CV deep-dive categories. The French set follows interview conventions in France (vouvoiement, salary expectations, typical questions).
- **"What they are really testing"** shown with each question.
- **Answer out loud or type**: the device's speech recognition listens in the question's language (`en_US` or `fr_FR`).
- **Model answer hidden until you try**, then shown with its key phrases.
- **Keyword feedback** that understands accents and apostrophes, so `l'equipe` matches `équipe`.
- **Personal questions**: import your own questions and answers (for example, based on your CV) from a JSON file kept outside the repository.
- **Progress**: streak, XP, level and weak areas, all calculated from your session history.
- **Local-first storage** (SQLite through Drift) on Android and in the browser, with **sync between devices** through Firestore when signed in.
- **Email and password sign-in** (Firebase Auth). Required on Android; the web build currently runs without Firebase and keeps data in the browser.

Not built yet (see the roadmap): audio recording and playback, speaking metrics, AI feedback, pronunciation practice, voice mock interviews.

---

## How it works

```
lib/
  core/        text normalization, theme, router, Firebase setup, shared widgets
  data/
    models/      Question, SessionResult, UserSettings, ...
    questions/   built-in bank (JSON assets) + personal questions
    local/       Drift database: the source of truth for the UI
    remote/      RemoteStore interface + Firestore implementation
    sync/        two-way sync between the two
  features/    one folder per screen: home, practice, library, progress, profile, ...
assets/questions/   en.json, fr.json (the built-in bank)
```

**Design decisions**

- **Local first.** The UI only reads from the local database. Sync runs in the background, so the app never waits for the network.
- **Progress is calculated, never stored.** Streak and XP come from the session history, so two devices that share the same sessions always agree.
- **Simple, safe sync.** Sessions are append-only and merged by id. Settings and personal questions use last-write-wins, and deletions sync as tombstones. Every step can be repeated safely, so an interrupted sync is finished by the next one.
- **Personal data never ships in a build.** Assets end up in every APK and web build, so personal answers are imported at runtime and stored only in your database and your private Firestore documents.
- **Content is tested like code.** Tests read the real question files and check, for example, that every keyword appears in its model answer.

**Stack:** Flutter, Riverpod, go_router, Drift (SQLite / WebAssembly), Firebase Auth and Firestore (free Spark plan), speech_to_text, GitHub Actions.

---

## Running it

Requires Flutter 3.41.

```bash
flutter pub get
flutter run -d chrome        # web, local-only
flutter run -d <android-id>  # Android, with Firebase sign-in and sync
flutter test
```

After changing the database schema in `lib/data/local/app_database.dart`:

```bash
dart run build_runner build --delete-conflicting-outputs
```

### Firebase

The Android app uses the Firebase project in `android/app/google-services.json`. Security rules are in [`firestore.rules`](firestore.rules): each user can only read and write their own documents. To deploy them:

```bash
firebase deploy --only firestore:rules
```

To enable Firebase on the web build, run `flutterfire configure` for the web platform and initialize Firebase with the generated options.

---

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

---

## Testing

- Unit tests: text normalization, keyword feedback, question parsing, progress calculation, settings.
- Database tests on in-memory SQLite, including the schema migration.
- Sync tests with two simulated devices and a fake cloud.
- Widget tests for onboarding.
- Content tests on the real question files.

CI runs code-generation checks, analysis and tests on every push and pull request, then builds the web app and an Android APK.
