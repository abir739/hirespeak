# HireSpeak

**Practise job interviews out loud, in English and French.**

HireSpeak is a personal Flutter app for rehearsing interview questions in a second or third language. You answer out loud, the app transcribes what you said, and you compare it with a model answer. Over time it tracks what you practised and where you are weak.

It is built for one person, runs on **Android and the web**, and uses **free services only**.

> Status: early development. Milestones 1 (foundations) and 2 (practice) are done, and Milestone 3 (AI coach) has started. See the [roadmap](docs/ROADMAP.md) for what comes next.

---

## What works today

- **Bilingual question bank**: 25 English and 21 French questions across HR, behavioural, technical and CV deep-dive categories. The French set follows interview conventions in France (vouvoiement, salary expectations, typical questions).
- **"What they are really testing"** shown with each question.
- **Free practice, with no time limit**: choose the language, a category or only your own questions, then answer one question after another until you stop. Questions you have never answered come first, then your weakest ones, and none repeats until you have answered them all.
- **Record your answer, then fix the transcript**: a timer shows the 45-second to 2-minute target while you speak.
  - **Android**: the answer is recorded and transcribed **on the phone** with Whisper (base model, 148 MB, downloaded once from the Profile screen). Audio never leaves the device.
  - **Web**: the browser shows live captions while you speak (in Chrome, the browser sends the audio to Google's speech service), and the recording can be replayed until you close the tab.
  - You can always correct misheard words, or type instead of speaking.
- **Delivery feedback**, calculated on the device: answer length, words per minute, filler words (*um, you know, basically* / *euh, du coup, en fait, genre*) and long pauses.
- **Playback** of your answer. On Android, the 30 newest recordings are kept.
- **Practice history** with every transcript, score and delivery summary.
- **Model answer hidden until you try**, then shown with its key phrases.
- **Keyword feedback** that understands accents and apostrophes, so `l'equipe` matches `équipe`.
- **Personal questions**: import your own questions and answers (for example, based on your CV) from a JSON file kept outside the repository.
- **Progress**: streak, XP, level and weak areas, all calculated from your session history.
- **Local-first storage** (SQLite through Drift) on Android and in the browser, with **sync between devices** through Firestore when signed in.
- **No account needed.** Everything works on the device from the first launch. An optional email and password account (Firebase Auth), from Profile or onboarding, syncs sessions, settings and your own questions between devices; what you practised before signing in is uploaded. The web build currently runs without Firebase and keeps data in the browser.

- **AI coach** (Android, on demand): a summary, the STAR structure of behavioural answers, what worked and what to improve, language corrections with a short explanation, and a better version of your own answer at C1 level. Only the text of the answer is sent, after you accept it once on the device. The review is saved with the session.
- **Questions for a job offer** (Android): paste an offer and get 8 questions its interviewer would likely ask (HR, behavioural, technical and one about your CV), in English or French, with what each question tests and an example answer. Add a few lines about your experience and the example answers use it; anything they can't know stays a `[placeholder]`. The questions are saved as your own questions, so they sync, get scored and can be reviewed by the AI coach.

Not built yet (see the roadmap): pronunciation practice, voice mock interviews.

---

## How it works

```
lib/
  core/
    speech/      recorder, speech engines (Whisper / browser), speaking metrics
    text/        accent- and apostrophe-aware normalization
    ...          theme, router, Firebase setup, shared widgets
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
- **One speech interface, two engines.** Android records first and then transcribes with Whisper, because Android's own recognizer can't share the microphone with a recorder. The web uses the browser's live recognition. Conditional imports keep the native Whisper code out of the web build.
- **Downloads are verified.** The speech model is checked against its size and SHA-256 before use, so an interrupted download never leaves a broken model.
- **Audio stays local.** Sessions sync; recordings don't. Speaking metrics are small numbers that sync with the session.
- **The AI only reviews; the app checks.** Gemini must answer with JSON that follows a schema, and the app validates every field again before showing it. A correction whose original words are not in your transcript is dropped, so the AI can't correct something you never said, and missing details in the better version are left as `[placeholders]` instead of invented.
- **Free, and still useful when the quota runs out.** The coach tries `gemini-flash-lite-latest`, which has the largest free daily quota, then `gemini-flash-latest`. A model with no quota left or a temporary error is skipped; an answer that doesn't validate gets one more try. When everything is used up, the app says so, and the on-device feedback keeps working.
- **Progress is calculated, never stored.** Streak and XP come from the session history, so two devices that share the same sessions always agree.
- **Simple, safe sync.** Sessions are append-only and merged by id. Settings and personal questions use last-write-wins, and deletions sync as tombstones. Every step can be repeated safely, so an interrupted sync is finished by the next one.
- **Personal data never ships in a build.** Assets end up in every APK and web build, so personal answers are imported at runtime and stored only in your database and your private Firestore documents.
- **Content is tested like code.** Tests read the real question files and check, for example, that every keyword appears in its model answer.

**Stack:** Flutter, Riverpod, go_router, Drift (SQLite / WebAssembly), Firebase Auth, Firestore and Firebase AI Logic with the Gemini Developer API (free Spark plan), record, just_audio, whisper.cpp (through whisper_ggml), the Web Speech API (through speech_to_text), GitHub Actions.

---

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

### Firebase

The Android app uses the Firebase project in `android/app/google-services.json`. Security rules are in [`firestore.rules`](firestore.rules): each user can only read and write their own documents. To deploy them:

```bash
firebase deploy --only firestore:rules
```

Redeploy them whenever `firestore.rules` changes: for example, sessions with speaking metrics are rejected by older rules, and sync then shows an error until the new rules are live.

To enable Firebase on the web build, run `flutterfire configure` for the web platform and initialize Firebase with the generated options.

The AI coach needs **Firebase AI Logic** with the **Gemini Developer API** enabled in the Firebase console (AI Logic > Get started). It works on the Spark plan; don't link a billing account, or usage becomes paid. To use other models, build with `--dart-define=COACH_MODELS=model-a,model-b`.

Firebase also requires **App Check** for every AI Logic call. Its Android production provider (Play Integrity) is set up through the Google Play Console, which has a fee, so HireSpeak uses the App Check debug provider as a list of allowed devices instead:

1. Create `app_check.local.json` at the project root (git ignores it) with a random UUID:
   ```json
   { "APP_CHECK_DEBUG_TOKEN": "<a random UUID>" }
   ```
2. In the Firebase console, open App Check > Apps, then the Android app's menu > Manage debug tokens, and add the same value.
3. Build or run with the file: `flutter run --dart-define-from-file=app_check.local.json`.

A build made without the file works fully, except that the AI coach says it isn't available. Never publish an APK built with the file, since the token can be read from it; if a token leaks, delete it in the console and make a new one.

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

- Unit tests: text normalization, keyword feedback, speaking metrics in both languages, question parsing, progress calculation, settings.
- Verified-download tests against a local HTTP server (wrong size, wrong checksum, errors, no leftover files).
- Practice-session tests with a fake recorder and speech engine: record, transcribe, correct, retake, failures, recording clean-up.
- Database tests on in-memory SQLite, including both schema migrations.
- Sync tests with two simulated devices and a fake cloud.
- Widget tests for onboarding and the practice flow.
- Content tests on the real question files.

CI runs code-generation checks, analysis and tests on every push and pull request, then builds the web app and an Android APK.
