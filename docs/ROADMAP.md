# Roadmap

HireSpeak is a personal app for practising job interviews out loud in English and French (France). It targets **Android and the web**, and every tool and service it uses must be **free**: no paid APIs, no billing account on the Firebase project, no app store fees.

Each milestone ends with an app that is usable on its own. There are no deadlines; quality comes first.

## Principles

- **On the device first.** Audio, transcription and speaking metrics stay on the device. Only text goes to the cloud, and only when needed.
- **Free tiers only, and safe when they run out.** If a free AI quota is used up, the app keeps working with on-device features.
- **Honest documentation.** The README lists only what is built.
- **Content is tested like code.**

## Milestone 1: foundations (done)

- [x] Accent- and apostrophe-aware keyword matching (French works)
- [x] Bilingual question bank as JSON assets, with categories and "what they are testing"
- [x] Speech recognition in the question's language (`en_US`, `fr_FR`)
- [x] Personal questions imported from a private JSON file, never bundled
- [x] Local-first Drift database on Android and web
- [x] Progress calculated from session history
- [x] Firestore sync with owner-only security rules
- [x] CI: generated-code check, analysis, tests, web and APK builds
- [x] Android and web only (iOS and desktop removed)

## Milestone 2: practice

- Record your answer and play it back (Android and web)
- Speaking metrics, calculated on the device: words per minute, pauses, answer length against a 60–90 second target, filler words (*um, like, basically* / *euh, ben, du coup, en fait, genre, voilà*)
- Session history screen with transcript and metrics
- Language-aware tests for every metric

## Milestone 3: AI coach

- Paste a job description to get questions tailored to it and to your personal questions
- Feedback after each answer, returned as validated JSON: STAR structure, content, and language corrections with explanations
- A rewritten version of your own answer, at C1 level rather than native-perfect
- A phrasebook of corrected sentences, reviewed with spaced repetition (FSRS)
- Free tier only (Gemini through Firebase AI Logic on the Spark plan), behind an interface so the provider can change
- Only text is sent, with an option to remove names first; the free tier's terms allow Google to use the content

## Milestone 4: pronunciation and listening

- Model answers read aloud with the device's text-to-speech voices
- Read-aloud drills
- Intelligibility check: on-device speech recognition transcribes your reading, and the words it gets wrong are the ones to practise

## Milestone 5: mock interview

- A voice interviewer that asks follow-up questions: listen, transcribe, think, speak
- Personas: HR screening, tech lead, French recruiter
- A scorecard at the end

## Milestone 6: polish

- Private mode with an on-device model (Gemma) on the phone and in the browser, depending on hardware
- Accessibility pass
- Case study and short demo video
- APK on GitHub Releases, web app on Firebase Hosting

## Known limitations

- Deleting your practice history on one device does not remove sessions that another device recorded but has not synced yet.
- The Android application id is still `com.example.hirespeak`. Changing it means registering a new Android app in Firebase.
- The web build has no Firebase configuration yet, so it keeps data in the browser only.
