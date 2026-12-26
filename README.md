# HireSpeak

**Practise job interviews out loud, in English and French, with an AI coach.**

You answer a question out loud. The phone turns your answer into text, gives feedback on what you said and how you said it, and an AI coach corrects your language and suggests a better version of your own answer. You can also paste a job offer and practise the questions its interviewer would likely ask.

Built with Flutter for **Android and the web**. It uses **free services only**: no subscription and no paid APIs.

<p align="center">
  <img src="docs/media/practice-fr.png" width="200" alt="A French interview question with the Record button">
  <img src="docs/media/coach.png" width="200" alt="AI coach: what to improve and language corrections">
  <img src="docs/media/job-offer.png" width="200" alt="A job offer with its skills and questions">
  <img src="docs/media/job-question.png" width="200" alt="A question for the job offer with an example answer">
</p>

## Demo

| Answer a question, get AI feedback | Paste a job offer, get its questions |
| :---: | :---: |
| <img src="docs/media/demo-coach.gif" width="280" alt="Typing an answer, then the AI coach review"> | <img src="docs/media/demo-job.gif" width="280" alt="Pasting a job offer, then the questions made for it"> |

Real AI responses, sped up.

## Features

- **45 interview questions in English and French** (HR, behavioural, technical and CV), each with what the interviewer is really testing and a model answer. The French questions follow interview conventions in France.
- **Speech to text on the phone.** Whisper runs on the device, so audio never leaves it. On the web, the browser shows live captions. You can fix the text or type instead.
- **Instant feedback without AI:** key points covered, words per minute, filler words (*um, basically* / *euh, du coup*) and long pauses.
- **AI coach:** STAR structure, what worked, what to improve, language corrections with a short explanation, and a better version of your own answer.
- **Questions for a job offer:** paste an offer and get up to 8 likely questions with example answers. Facts the app doesn't know stay as `[placeholders]`, so nothing is invented.
- **Unlimited practice** that puts unanswered and weak questions first, plus streak, XP and weak areas.
- **Works offline, no account needed.** Data is stored on the device first; an optional account syncs it between devices.

The AI features currently run on Android only. See the [roadmap](docs/ROADMAP.md) for what comes next: pronunciation practice and voice mock interviews.

## How it's built

- **Flutter** with Riverpod, go_router and Drift (SQLite on Android, WebAssembly on the web).
- **Local first:** the UI reads only from the local database; Firestore sync runs in the background with tombstones and last-write-wins.
- **Gemini through Firebase AI Logic** on the free plan, with App Check. Every AI answer must match a JSON schema and is checked again by the app before it is shown; when the free quota runs out, the app falls back to another model and then to on-device feedback.
- **whisper.cpp** on Android, with a verified model download (size and SHA-256).
- **More than 390 tests** (unit, widget, database migrations, sync between two simulated devices) and GitHub Actions CI that builds the web app and the APK.

More details: [architecture and design decisions](docs/ARCHITECTURE.md) · [running and setup](docs/SETUP.md) · [roadmap](docs/ROADMAP.md)

## Run it

```bash
flutter pub get
flutter run        # add -d chrome for the web
flutter test
```

The AI features need a Firebase project; see [setup](docs/SETUP.md).
