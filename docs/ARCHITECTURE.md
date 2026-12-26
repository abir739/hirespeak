# How HireSpeak works

## Code layout

```
lib/
  core/
    speech/      recorder, speech engines (Whisper / browser), speaking metrics
    text/        accent- and apostrophe-aware normalization
    ...          theme, router, Firebase setup, shared widgets
  data/
    models/      Question, SessionResult, Job, UserSettings, ...
    questions/   built-in bank (JSON assets) + personal questions
    local/       Drift database: the source of truth for the UI
    remote/      RemoteStore interface + Firestore implementation
    sync/        two-way sync between the two
  features/    one folder per screen: home, practice, coach, jobs, library, progress, profile, ...
assets/questions/   en.json, fr.json (the built-in bank)
```

## Design decisions

- **Local first.** The UI only reads from the local database. Sync runs in the background, so the app never waits for the network.
- **One speech interface, two engines.** Android records first and then transcribes with Whisper, because Android's own recognizer can't share the microphone with a recorder. The web uses the browser's live recognition. Conditional imports keep the native Whisper code out of the web build.
- **Downloads are verified.** The speech model is checked against its size and SHA-256 before use, so an interrupted download never leaves a broken model.
- **Audio stays local.** Sessions sync; recordings don't. Speaking metrics are small numbers that sync with the session.
- **The AI only suggests; the app checks.** Gemini must answer with JSON that follows a schema, and the app validates every field again before showing it.
  - A correction whose original words are not in your transcript is dropped, so the AI can't correct something you never said.
  - Missing details in an improved answer or an example answer are left as `[placeholders]` instead of invented. A generated question that contains a placeholder is dropped.
  - A job offer must give at least 4 valid questions, or nothing is saved.
- **Free, and still useful when the quota runs out.** The AI tries `gemini-flash-lite-latest`, which has the largest free daily quota, then `gemini-flash-latest`. A model with no quota left or a temporary error is skipped; an answer that doesn't validate gets one more try. When everything is used up, the app says so, and the on-device feedback keeps working.
- **Text is sent to the AI only after you agree.** The first time, a dialog explains what is sent; the choice is stored on the device. Audio is never sent.
- **Questions for a job offer are ordinary personal questions.** They are saved with the `me_` prefix and a `job:<id>` tag, so practice, scoring, the AI coach and sync work on them without extra code.
- **Progress is calculated, never stored.** Streak and XP come from the session history, so two devices that share the same sessions always agree.
- **Simple, safe sync.** Sessions are append-only and merged by id. Settings and personal questions use last-write-wins, and deletions sync as tombstones. Every step can be repeated safely, so an interrupted sync is finished by the next one.
- **Personal data never ships in a build.** Assets end up in every APK and web build, so personal answers are imported at runtime and stored only in your database and your private Firestore documents.
- **Content is tested like code.** Tests read the real question files and check, for example, that every keyword appears in its model answer.

## Stack

Flutter, Riverpod, go_router, Drift (SQLite / WebAssembly), Firebase Auth, Firestore and Firebase AI Logic with the Gemini Developer API (free Spark plan) and App Check, record, just_audio, whisper.cpp (through whisper_ggml), the Web Speech API (through speech_to_text), GitHub Actions.

## Testing

- Unit tests: text normalization, keyword feedback, speaking metrics in both languages, question parsing, progress calculation, settings, job language detection.
- Verified-download tests against a local HTTP server (wrong size, wrong checksum, errors, no leftover files).
- Practice-session tests with a fake recorder and speech engine: record, transcribe, correct, retake, failures, recording clean-up.
- AI tests with fake models: validation of every field, retries, falling back to the next model, quota and setup errors.
- Database tests on in-memory SQLite, including every schema migration.
- Sync tests with two simulated devices and a fake cloud.
- Widget tests for onboarding, the practice flow, the AI coach, routing and the job offer flow.
- Content tests on the real question files.

CI runs code-generation checks, analysis and tests on every push and pull request, then builds the web app and an Android APK.
