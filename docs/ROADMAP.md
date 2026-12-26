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

## Milestone 2: practice (done)

- [x] Record your answer and play it back (Android and web)
- [x] On-device transcription on Android with Whisper base (148 MB, downloaded once and verified); live browser captions on the web
- [x] Editable transcript before scoring, and a "type instead" option
- [x] Speaking metrics, calculated on the device: words per minute, long pauses, answer length against a 45 s to 2 min target, filler words in English and French
- [x] Metrics sync with the session; audio stays on the device (newest 30 kept)
- [x] Practice history screen with transcript and metrics
- [x] Language-aware tests for every metric
- [x] Free practice: unlimited questions in a row, filtered by language, category or your own questions; unanswered and weakest questions first

## Milestone 3: AI coach

- [x] Feedback after each answer, on demand, returned as validated JSON: STAR structure, strengths, improvements, and language corrections with explanations
- [x] A rewritten version of your own answer, at C1 level rather than native-perfect, with placeholders instead of invented details
- [x] Free tier only (Gemini through Firebase AI Logic on the Spark plan), behind an interface so the provider can change; `-latest` model aliases with a fallback
- [x] Only text is sent, after a one-time consent on the device that explains the free tier's terms (Google may use the content)
- [x] Paste a job description to get questions tailored to it and to your background, with example answers that use placeholders instead of invented facts
- Sync AI reviews between devices (new Firestore rules)
- An eval suite: labelled answers, checked offline on every PR and against the real model weekly
- A phrasebook of corrected sentences, reviewed with spaced repetition (FSRS)
- An option to remove names before sending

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

- AI reviews are saved on the device that asked for them; they don't sync yet.
- The free Gemini quota is small (Google shows the live limits per model in AI Studio) and can change without notice.
- The AI coach only works on devices whose App Check debug token is registered in the Firebase console. Play Integrity would let any install use it, but it needs a paid Play Console account.
- Job offers are saved on the device that made them. Their questions sync as your own questions, but another device doesn't list them under the job.
- Example answers for a job are a starting point: the model sometimes adds a claim that isn't in your background, so read them before learning them.
- Deleting your practice history on one device does not remove sessions that another device recorded but has not synced yet.
- The web build has no Firebase configuration yet, so it keeps data in the browser only.
- whisper_ggml bundles a minimal FFmpeg build, which makes the APK noticeably larger. Per-ABI APKs (`flutter build apk --split-per-abi`) keep each download smaller.
- Whisper base can mishear accented speech or technical terms; that's why the transcript is editable. A larger model (small, 488 MB) is more accurate but slower on a phone.
- On the web, recordings are temporary: they can be replayed until the tab is closed.
- Live captions on the web need a browser with the Web Speech API (Chrome or Edge). In other browsers, the answer is still recorded and you type the transcript.
