# Studeaze

[![License: GPL v3](https://img.shields.io/badge/License-GPLv3-blue.svg)](LICENSE)
[![Flutter](https://img.shields.io/badge/Flutter-3.10%2B-02569B?logo=flutter)](https://flutter.dev)
[![Firebase](https://img.shields.io/badge/Firebase-Auth%20%7C%20Firestore%20%7C%20FCM-FFCA28?logo=firebase)](https://firebase.google.com)
[![Supabase](https://img.shields.io/badge/Supabase-pgvector%20RAG-3ECF8E?logo=supabase)](https://supabase.com)

> **Knowing what, how, and when to study shouldn't be a barrier to your educational success.**  
> **Studeaze** is an open-source, AI-assisted study planner and exam coach built with Flutter for secondary school and university students.

---

## Features

- **Personalized Study Plan Generator** — Automatically distributes syllabus topics across days leading up to your exam date based on your daily study-hour goal, with subject interleaving and missed-task rebalancing.
- **Subjects, Topics & Subtopics** — Track syllabus completion per subject, manage subtopic checklists, and archive completed academic terms.
- **AI Tutor with Document RAG & Voice Mode** — Streaming AI coaching (Groq / Gemini) with image OCR (Google ML Kit), PDF text extraction, semantic note retrieval (`pgvector`), speech-to-text input, and text-to-speech playback.
- **SM-2 Spaced Repetition Flashcards** — Auto-generated flashcards upon completing a topic, scheduled with SuperMemo-2 (SM-2) intervals.
- **Pomodoro Focus Timer & Analytics** — Track study sessions, log confidence ratings, identify weak topics, and visualize subject mastery and study streaks.
- **Offline Queue & Smart Reminders** — Queues task completions locally via SQLite when offline and schedules local/push study reminders.

---

## Tech Stack

| Layer | Technology |
| :--- | :--- |
| **Framework** | Flutter (Dart `^3.10.4`), Provider, GetIt |
| **Auth & Cloud DB** | Firebase Auth (Email/Password + Google Sign-In), Cloud Firestore |
| **Observability & Push** | Firebase Analytics, Firebase Crashlytics, Firebase Cloud Messaging, Local Notifications |
| **Vector RAG** | Supabase (`pgvector`) + Google Gemini Embeddings |
| **AI Inference** | Groq (`llama-3.3-70b-versatile` / `llama-3.1-8b-instant`) or Gemini (`gemini-1.5-flash`) |
| **OCR & Documents** | `google_mlkit_text_recognition`, `pdfx`, `image_picker`, `file_picker` |

---

## Project Structure

```text
lib/
├── core/
│   ├── config/         # Compile-time environment configuration (ApiConfig)
│   ├── di/             # GetIt service locator setup
│   ├── error/          # AppErrorBoundary & ConfigErrorScreen
│   ├── models/         # AppUser, Subject, Topic, StudyTask, Flashcard, etc.
│   ├── providers/      # State management (App, Subject, Schedule, Analytics, Flashcard, Chat)
│   ├── repositories/   # Firestore & AI provider repositories
│   ├── services/       # StudyPlanGenerator, RagService, DocumentService, NotificationService, OfflineQueue
│   ├── theme/          # Light & dark glassmorphic theme definitions
│   └── widgets/        # Reusable UI components
└── features/
    ├── auth/           # Login & registration screens
    ├── dashboard/      # Progress dashboard & MasteryTreeWidget
    ├── home/           # Daily overview, streak stats, & task rebalancer
    ├── onboarding/     # 5-step exam & subject setup flow
    ├── session/        # Pomodoro focus timer & SM-2 flashcard review
    ├── settings/       # Profile editing, semester archive, legal links, & account deletion
    ├── splash/         # Animated splash & auto-login gate
    ├── study_plan/     # Weekly schedule calendar & custom task creation
    ├── subjects/       # Subject, topic, & subtopic management
    └── tutor/          # Streaming AI Tutor chat with OCR/PDF & voice mode
firebase/
└── firestore.rules     # User-scoped Firestore security rules
supabase/
├── schema.sql          # pgvector table, RLS policy, & user-scoped similarity RPC
└── functions/ai-proxy/ # Edge Function template to keep AI keys off client binaries
```

---

## Getting Started (Local Development)

### 1. Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (Dart `^3.10.4`)
- A **Firebase** project (Auth + Firestore + Messaging enabled)
- A **Supabase** project (with `pgvector` enabled)
- A **Groq** and/or **Google AI** API key

### 2. Clone & Install Dependencies
```bash
git clone https://github.com/BriceLeke/Studeaze.git
cd Studeaze
flutter pub get
```

### 3. Configure Firebase & Supabase
1. **Firebase Android config**: Copy `android/app/google-services.json.example` to `android/app/google-services.json` and replace it with the real file downloaded from your Firebase Console (`android/app/google-services.json` is git-ignored).
2. **Firestore rules**: Deploy `firebase/firestore.rules` to your Firebase project so each user can only read/write their own `users/{uid}` documents.
3. **Supabase schema**: Run `supabase/schema.sql` in your Supabase SQL Editor to create `document_sections` and the `match_document_sections` RPC.

### 4. Run the App
Pass environment variables at build/run time using `--dart-define` (never commit real keys):

```bash
flutter run \
  --dart-define=SUPABASE_URL=https://your-project.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=your-supabase-anon-key \
  --dart-define=GROQ_API_KEY=your-groq-api-key \
  --dart-define=GOOGLE_AI_KEY=your-google-ai-key
```

> **Production Security Note:** For public mobile builds, deploy `supabase/functions/ai-proxy/index.ts` (or an equivalent backend proxy) and pass `--dart-define=AI_PROXY_URL=...` instead of bundling AI API keys in the client binary.

---

## Testing & Static Analysis

```bash
flutter analyze --no-pub
flutter test --no-pub
```

---

## Release Build Setup (Android)

1. Copy `android/key.properties.example` to `android/key.properties` and point it to your release keystore (`.jks`, git-ignored).
2. Build an Android App Bundle:
   ```bash
   flutter build appbundle --release \
     --dart-define=SUPABASE_URL=... \
     --dart-define=SUPABASE_ANON_KEY=... \
     --dart-define=AI_PROXY_URL=...
   ```

---

## Contributing

Contributions are welcome! Because this is an open-source project:
1. Fork the repository and create a feature branch (`git checkout -b feat/your-feature`).
2. Never commit API keys, `google-services.json`, `key.properties`, or `.jks` files.
3. Run `flutter analyze --no-pub` and `flutter test --no-pub` before opening a Pull Request.

---

## Legal & License

- **License:** [GNU General Public License v3.0 (GPL-3.0)](LICENSE)
- **Privacy Policy:** [PRIVACY_POLICY.md](PRIVACY_POLICY.md)
- **Terms of Service:** [TERMS_OF_SERVICE.md](TERMS_OF_SERVICE.md)
