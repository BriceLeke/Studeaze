# Privacy Policy for Studeaze

**Effective Date:** December 14, 2026  
**Developer:** Leke Tech (`support@leketech.com`)

Studeaze ("we", "our", or "the App") is an open-source, AI-assisted study planner built for students. This Privacy Policy explains what information the App collects, how it is used, and how you can delete your data.

## 1. Information We Collect

- **Account Information:** Name, email address (or phone identifier), and authentication metadata provided via Email/Password or Google Sign-In (Firebase Authentication).
- **Study Profile & Progress Data:** Exam type, target exam date, preparation level, daily study hour goals, subjects, syllabus topics, scheduled tasks, Pomodoro sessions, confidence ratings, and flashcards stored in Google Cloud Firestore.
- **AI Tutor Conversations & Study Documents:** Chat messages with Studeaze AI and text extracted from images or PDFs you upload for study assistance. Text chunks and vector embeddings may be stored in Supabase (`document_sections`) scoped to your user ID.
- **Voice & Camera Inputs (Optional):** Microphone audio used solely for on-device/platform speech-to-text when you activate voice mode; camera/gallery photos used solely for OCR text extraction.
- **Diagnostics & Notifications:** Firebase Cloud Messaging (FCM) device tokens for study reminders, plus anonymized crash reports (Firebase Crashlytics) and usage analytics (Firebase Analytics) in release builds.

## 2. How We Use Your Information

- To authenticate your account and sync your study plan across sessions.
- To generate personalized study schedules, spaced-repetition revisions, flashcards, and AI Tutor responses.
- To deliver scheduled study reminders and proactive nudges.
- To diagnose crashes and improve app stability.

## 3. Third-Party Services

Studeaze relies on the following third-party providers to operate:
- **Google Firebase** (Authentication, Cloud Firestore, Cloud Messaging, Analytics, Crashlytics)
- **Supabase** (PostgreSQL / pgvector storage for indexed study note sections)
- **AI Providers** (Groq and/or Google Gemini APIs for chat completions, flashcard generation, and text embeddings)

We do **not** sell your personal data or show third-party advertising.

## 4. Data Retention & Account Deletion

You can permanently delete your account and associated data at any time:
- **In-App:** Go to **Settings → Delete Account & Data**. This deletes your Firestore user profile, subjects, topics, tasks, sessions, flashcards, chat history, indexed document sections, and Firebase Authentication account.
- **Via Email:** Contact `support@leketech.com` from your registered email address with the subject **"Delete Studeaze Account"**.

## 5. Children's Privacy

Studeaze is designed for secondary school and older students. If you are under the age required by local law to consent to online services (e.g., 13 in the US or 16 in the EEA), please use the App only with parental or guardian consent.

## 6. Contact Us

For privacy questions or data requests, contact: **support@leketech.com**
