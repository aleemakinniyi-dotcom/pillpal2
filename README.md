# PillPal: A Cross-Platform Mobile Application for Smart Medication Reminders, Adherence Tracking and Doctor-Patient Care Coordination

**Final Year Project Documentation**

| | |
|---|---|
| **Author** | Akinniyi Aleem Akinrinola |
| **Matriculation Number** | 2021005229 |
| **Supervisor** | Prof. J. O. Emuoyibofarhe |
| **Head of Department** | Prof. O. T. Adedeji |
| **Department** | Information System |
| **Institution** | Ladoke Akintola University of Technology (LAUTECH) |
| **Version** | 2.0.0 |
| **Platforms** | Android and iOS (single Flutter codebase) |

---

## Abstract

PillPal is a cross-platform mobile application developed to address the widespread problem of poor medication adherence. The application provides intelligent, timezone-accurate medication reminders, detailed adherence analytics, and secure cloud-backed data management. It is built with the Flutter framework and integrated with Supabase, a managed PostgreSQL backend-as-a-service, delivering a consistent experience on both Android and iOS from a single codebase.

Version 2.0 extends the platform beyond the individual patient into a two-sided care coordination system. Patients and clinicians now hold distinct account roles and may form consent-based connections. A connected doctor can monitor a patient's adherence statistics, prescribe medications remotely, pause or discontinue a prescription, receive automated alerts when a patient's supply runs low or when doses are repeatedly missed, and respond to refill requests. Patients retain full control of these relationships and can raise an emergency alert that reaches every connected clinician together with their emergency contact details.

The project demonstrates the practical application of mobile software engineering principles, including local-first data architecture, timezone-correct background notification scheduling, secure authentication, database-enforced authorisation through PostgreSQL Row Level Security, and privacy-preserving system design, applied to a real healthcare problem.

---

## 1. Introduction

Medication non-adherence is a significant global health challenge. Studies estimate that approximately 50 percent of patients with chronic conditions do not take their medications as prescribed, resulting in preventable disease progression, avoidable hospital readmissions and increased healthcare costs. The issue is particularly prevalent among elderly patients, patients managing several medications simultaneously, and patients following complex dosing schedules.

PillPal addresses this problem by placing an intelligent medication management assistant directly in the patient's pocket. The application removes the common barriers to adherence, namely forgetting to take medication, confusion about schedules, and losing track of supply, by providing timely notifications, visual adherence tracking and a clean interface designed for users of all ages and levels of technical confidence.

Version 2.0 recognises that adherence is not purely an individual behaviour. Clinicians who prescribe medication rarely have visibility into whether it is actually taken, and patients who run out of supply between appointments often have no simple way to say so. By connecting the two parties inside the same application, PillPal closes that feedback loop while keeping the patient in control of what is shared.

---

## 2. Problem Statement

Many patients, especially those managing chronic illnesses such as hypertension, diabetes, HIV and epilepsy, struggle to consistently take their medications at the right times, in the right doses, and for the full prescribed duration. Existing paper-based methods such as pill organisers and written schedules are passive and provide no reminders. Generic calendar applications are not purpose-built for medication management and lack adherence analytics.

Clinicians face a complementary problem. Between consultations they have no reliable picture of whether a prescription is being followed, and they learn about a lapse only when the patient's condition deteriorates or the patient volunteers the information at the next appointment.

There is therefore a clear need for a dedicated, easy-to-use mobile solution that:

1. Sends smart, timely reminders for each medication.
2. Records whether medications are actually taken.
3. Provides analytics that help both patients and clinicians identify adherence patterns.
4. Allows a clinician to monitor and adjust a treatment plan between appointments.
5. Alerts a clinician automatically when a patient runs low on supply or repeatedly misses doses.
6. Stores health data securely and shares it only with the explicit consent of the patient.
7. Continues to function reliably when the device has limited or no internet access.

---

## 3. Aim and Objectives

**Aim:** To design and develop a cross-platform mobile application that improves medication adherence through intelligent reminders, data-driven adherence tracking, and structured coordination between patients and their clinicians.

**Objectives:**

1. Implement a secure user authentication system with email verification and role selection.
2. Enable patients to register and manage multiple medications with customisable reminder schedules.
3. Develop a notification system that fires accurate, timezone-aware reminders even when the device is idle or has been restarted.
4. Build an adherence tracking module that computes and visualises daily, weekly and monthly adherence rates.
5. Integrate an appointment management module with automatic pre-appointment reminders.
6. Implement a local-first data storage strategy using SQLite, with Supabase as the cloud synchronisation and backup layer.
7. Design an accessible, responsive interface supporting both light and dark themes.
8. Establish consent-based doctor-patient connections that either party may initiate and either party may end.
9. Allow clinicians to prescribe, pause, resume and discontinue medications remotely, and to view per-patient adherence statistics.
10. Generate automated clinical alerts for low medication stock and repeated missed doses.
11. Provide an emergency alert facility that notifies connected clinicians together with the patient's emergency contact details.
12. Enforce all cross-user access rules at the database layer rather than in application code, so they cannot be bypassed.

---

## 4. System Architecture

PillPal follows a **local-first architecture**. All core patient data is stored on the device in a local SQLite database, allowing the application to function fully offline. Supabase serves as the authentication provider, the cloud backup layer, and the coordination channel between a patient and their clinicians.

```
┌────────────────────────────────────────────────────────┐
│                      Flutter App                       │
│  ┌───────────────┐      ┌───────────────────────────┐  │
│  │   UI Layer    │◄────►│      Service Layer        │  │
│  │  (Screens)    │      │  - AuthService            │  │
│  │               │      │  - DatabaseService        │  │
│  │  Patient UI   │      │  - NotificationService    │  │
│  │  Doctor UI    │      │  - DoctorPatientService   │  │
│  └───────────────┘      └───────────────────────────┘  │
│  ┌──────────────────────────────────────────────────┐  │
│  │                   Data Layer                     │  │
│  │  Local:  SQLite (sqflite), primary store         │  │
│  │  Remote: Supabase PostgreSQL, protected by RLS   │  │
│  └──────────────────────────────────────────────────┘  │
└────────────────────────────────────────────────────────┘
          │                              │
   Flutter Local                   Supabase Cloud
   Notifications                   - Auth (JWT, email OTP)
   (timezone aware,                - user_profiles
    survives reboot)               - doctor_patient_connections
                                   - patient_medications
                                   - patient_medication_logs
                                   - doctor_notifications
                                   - refill_requests
                                   - shared_appointments
                                   - avatars storage bucket
```

### 4.1 Data Flow

The patient's device remains the source of truth for their own records. Medications, dose logs and appointments are written to SQLite first, so every action succeeds without a network connection. A background synchronisation step then mirrors the relevant subset upward to Supabase so that connected clinicians can see it. Synchronisation is best-effort: a failure is silent and never blocks the interface, and the next application launch retries.

Data flowing in the opposite direction, such as a new prescription or a status change made by a doctor, is pulled when the patient's home screen loads. Conflicts are resolved by comparing modification timestamps, with the more recent change winning.

### 4.2 Authorisation Model

Authorisation is deliberately not implemented in the Flutter client. Every table in the remote database has Row Level Security enabled, and the policies define precisely which rows each authenticated user may read or write. A user calling the REST API directly with their own token is subject to exactly the same restrictions as the application interface. The client is therefore untrusted by design, which is the appropriate posture for an application handling medical data.

---

## 5. Technology Stack

| Layer | Technology | Justification |
|---|---|---|
| Frontend framework | Flutter (Dart) | Single codebase for Android and iOS, high rendering performance, rich widget ecosystem |
| Backend and authentication | Supabase | Managed PostgreSQL, built-in JWT authentication, Row Level Security, generous free tier |
| Local database | SQLite via `sqflite` | Offline-first storage, fast queries, no network dependency for core features |
| Notifications | `flutter_local_notifications` | Supports exact alarm scheduling and full-screen alerts, works when the app is closed |
| Timezone handling | `flutter_timezone` and `timezone` | Ensures reminders fire at the correct local time regardless of device timezone |
| Charts | `fl_chart` | Renders the adherence trend visualisation |
| Calendar | `table_calendar` | Powers the adherence history calendar view |
| Identifiers | `uuid` | Generates collision-free medication identifiers for remote prescriptions |
| State management | `ValueNotifier` (Flutter built-in) | Lightweight and sufficient for theme and profile refresh signalling, avoids an extra dependency |
| Transactional email | Gmail SMTP via Supabase custom SMTP | Required for OTP code delivery on the Supabase free tier |
| Schema management | Supabase CLI migrations, run by GitHub Actions | Versioned, reviewable and reproducible database changes |

---

## 6. Database Design

### 6.1 Local Database (SQLite, `pillpal.db`)

The local database is the primary data store for patient records. It is created automatically on first launch and is currently at schema version 5, with incremental upgrade steps preserving existing user data across application updates.

**Table: `user_profile`**

| Column | Type | Notes |
|---|---|---|
| id | TEXT PK | Matches the Supabase auth user ID |
| email | TEXT | User email address |
| name | TEXT | Full display name |
| username | TEXT | Unique handle, generated server-side |
| role | TEXT | `patient` or `doctor` |
| specialty | TEXT | Clinicians only, optional |
| clinic | TEXT | Clinicians only, optional |
| age | INTEGER | Optional |
| medical_conditions | TEXT | Free text, optional |
| allergies | TEXT | Free text, optional |
| emergency_contact | TEXT | Contact name, optional |
| emergency_contact_phone | TEXT | Phone number, optional |
| avatar_url | TEXT | Public URL from cloud storage |
| created_at, updated_at | TEXT | ISO 8601 datetimes |

**Table: `medications`**

| Column | Type | Notes |
|---|---|---|
| id | TEXT PK | `{userId}_{timestamp}` locally, UUID when prescribed remotely |
| user_id | TEXT | Owning user |
| name, dosage | TEXT | For example "Amlodipine", "10mg" |
| type | TEXT | Tablet, Capsule, Liquid, Injection, Drops, Inhaler, Cream, Other |
| schedule | TEXT | Daily, Every other day, Weekly, Custom |
| reminder_times | TEXT | JSON array of "HH:MM" strings |
| start_date, end_date | TEXT | ISO 8601, end date optional |
| total_pills | INTEGER | Optional pack size |
| remaining_pills | INTEGER | Decremented on each dose logged, editable after a refill |
| prescription_image_path | TEXT | Local file path, optional |
| notes | TEXT | Optional |
| status | TEXT | active, paused or completed |
| prescribed_by | TEXT | Prescribing clinician's user ID, null if self-entered |
| created_at, updated_at | TEXT | ISO 8601 |

**Table: `medication_logs`**

| Column | Type | Notes |
|---|---|---|
| id | TEXT PK | `{medicationId}_{timestamp}` |
| user_id, medication_id | TEXT | Owning user and medication |
| medication_name | TEXT | Denormalised for display and history |
| scheduled_time | TEXT | ISO 8601 |
| taken_time | TEXT | ISO 8601, null when not taken |
| status | TEXT | taken or skipped |
| notes | TEXT | Optional |
| created_at | TEXT | ISO 8601 |

**Table: `doctor_appointments`**

| Column | Type | Notes |
|---|---|---|
| id | TEXT PK | Generated at creation |
| user_id | TEXT | Owning user |
| doctor_name, specialty, location | TEXT | Required |
| appointment_date | TEXT | ISO 8601 |
| notes | TEXT | Optional |
| reminder_set | INTEGER | 1 for true, 0 for false |
| created_at, updated_at | TEXT | ISO 8601 |

**Table: `app_settings`**

| Column | Type | Notes |
|---|---|---|
| key | TEXT PK | Setting key |
| value | TEXT | Setting value |

### 6.2 Remote Database (Supabase PostgreSQL)

The remote schema is managed entirely through ten versioned migration files in `supabase/migrations/`, applied automatically by GitHub Actions on every push to the `main` branch. **Every table has Row Level Security enabled.**

**Table: `user_profiles`** holds identity, role and profile data for both account types.

| Column | Type | Notes |
|---|---|---|
| id | text PK | Matches `auth.uid()` |
| email, name | text | Required |
| username | text NOT NULL | Unique under a case-insensitive index, generated automatically |
| role | text | `patient` or `doctor`, defaults to `patient` |
| specialty, clinic | text | Clinicians only |
| age, medical_conditions, allergies | | Patient medical context |
| emergency_contact, emergency_contact_phone | text | Used by the emergency alert feature |
| avatar_url | text | Public URL from the `avatars` bucket |
| backup | text | JSON export of the full local database |

Access rules: users read and write only their own row. Any authenticated user may read profiles where `role = 'doctor'`, which supports doctor search. Clinicians may additionally read the profiles of patients with whom they hold a pending or active connection.

**Table: `doctor_patient_connections`** is the consent record linking the two roles.

| Column | Notes |
|---|---|
| doctor_id, patient_id | Unique together |
| status | `pending`, `active`, `declined`, `removed` or `removed_by_doctor` |
| initiated_by | `patient` or `doctor`, so each party sees only the requests it must act on |
| doctor_notes | Private clinical notes kept by the clinician |

Access rules: patients have full control over their own connections. Clinicians may read their own, update the status to accept or end a connection, and insert new requests only as themselves with `initiated_by` set to `doctor`.

**Table: `patient_medications`** is a synchronised mirror of the patient's local medications, allowing clinicians to view and manage them. Patients have full control of their own rows. Clinicians may read, insert (prescribe) and update (pause, resume, discontinue) rows belonging to patients with an **active** connection only.

**Table: `patient_medication_logs`** is a synchronised dose history that powers the clinician's adherence statistics. The patient owns the rows and an actively connected clinician may read them.

**Table: `doctor_notifications`** is the alert feed for clinicians, carrying four alert types: `low_stock`, `missed_doses`, `appointment` and `panic`.

**Table: `refill_requests`** records patient-initiated refill requests with `pending`, `approved` or `denied` status and an `acknowledged` flag ensuring each outcome is surfaced to the patient exactly once.

**Table: `shared_appointments`** mirrors appointments a patient booked with a connected clinician so that the clinician sees an upcoming appointment list.

**Storage bucket: `avatars`** is publicly readable, and users may write only into a folder matching their own user ID.

### 6.3 The Patient Lookup Function

`find_patient_by_username(text)` is the only mechanism by which a clinician can locate a patient. It is declared `SECURITY DEFINER`, so it can read rows that Row Level Security would otherwise hide, but it is deliberately constrained in three ways:

1. It matches the **complete** username only. There is no partial, prefix or fuzzy matching.
2. It returns **at most one row**.
3. It returns results only to a caller whose own profile has `role = 'doctor'`.

Together these prevent patient enumeration while still supporting the clinical workflow. The reasoning is expanded in section 8.

---

## 7. Core Features

### 7.1 Authentication and Account Management

- Email and password registration with mandatory email verification by one-time code.
- Role selection during profile setup, choosing between a patient and a clinician account.
- Secure JWT-based session management with automatic session restoration on restart.
- Password reset by emailed one-time code, followed by an in-app password change.
- Unverified users who attempt to sign in are routed to the verification screen and a fresh code is sent automatically.
- Signing up with an email that is already registered and verified is detected and routed to sign-in, rather than to a verification screen where no code could ever arrive.
- Password minimum length is enforced in the interface to match the server rule, so users are told before a failed request rather than after.
- Every account carries a unique username, so users sharing a display name remain distinguishable.

### 7.2 Medication Management

- Add, edit and delete medications with full details covering name, dosage, type, schedule, notes and an optional prescription photograph.
- Status lifecycle of active, paused and completed, preserved correctly when a medication is edited.
- Pill count tracking with automatic decrement on each dose logged, and a manually editable remaining count so a refill can be recorded.
- Search and filter by status.

### 7.3 Smart Notifications

- Timezone-aware scheduled notifications using the device's actual IANA timezone rather than UTC.
- Correct handling of every supported schedule: daily reminders repeat every day, weekly reminders repeat on the weekday the course began, and every-other-day reminders are scheduled as a rolling thirty-day series refreshed on each launch.
- Notification action buttons for "Mark as Taken" and "Snooze 10 minutes", working on both Android and iOS and from the lock screen.
- Two reminder styles selectable by the user: a standard notification, or a full-screen alarm that wakes the device screen.
- Appointment reminders fired twenty-four hours and one hour before each appointment.
- Notifications persist across device restarts.
- Notifications are cancelled at sign-out and rebuilt for the next user, so one person's medication names never appear on another person's lock screen.

### 7.4 Adherence Tracking

- One-tap dose logging from the home screen, with an undo action.
- Adherence rate calculated over rolling seven-day and thirty-day windows.
- Streak counter measuring consecutive days with at least one dose taken.
- Interactive calendar view of medication history.
- Line chart of daily adherence percentage across the past week.

### 7.5 Appointments

- Schedule appointments with clinician name, specialty, date, time and location.
- Connected clinicians appear as selectable chips that fill the form in a single tap.
- Automatic reminder notifications scheduled at creation.
- Upcoming and past appointments listed separately in chronological order.

### 7.6 Doctor and Patient Coordination

- Two account roles, chosen at profile setup and switchable later from Settings. The two modes store entirely separate data, so switching hides one dataset and reveals the other without deleting anything.
- Patients search for clinicians by name or username and send connection requests.
- Clinicians add patients by looking up an exact username the patient has shared with them.
- Whichever party receives a request may accept or decline it, and the requester is informed of the outcome.
- Either party may end an active connection. When a clinician ends one, the patient is shown an "Ended" entry with the option to reconnect, rather than the clinician silently disappearing.
- Connected clinicians see a patient's active medications, remaining pill counts, medical information and adherence statistics comprising thirty-day adherence rate, current streak, missed dose count and a recent activity feed.
- Clinicians keep private per-patient clinical notes.
- Clinicians prescribe medications directly into a connected patient's list, and may pause, resume or discontinue any medication they can see. The patient's application applies the change and reschedules or cancels the corresponding reminders on next launch.
- Patients request a refill in one tap from a low-stock medication. Clinicians approve or deny the request from their dashboard, and the outcome is surfaced to the patient.
- Appointments booked with a connected clinician are mirrored to that clinician's dashboard.

### 7.7 Clinical Alerts

- **Low stock**: raised automatically when a medication falls to seven doses or fewer, throttled to one alert per medication per day and reset when the medication is refilled.
- **Missed doses**: raised when a medication goes two or more consecutive days without a logged dose, similarly throttled.
- **Appointment**: raised when a patient books or reschedules an appointment with the clinician.
- **Emergency**: raised by the patient pressing the emergency control on the home screen. After an explicit confirmation, every connected clinician receives a high-priority alert carrying the patient's emergency contact name and telephone number.
- Clinicians control which alert categories appear through a dedicated Patient Alerts section in Settings, and receive a device notification when new alerts arrive.

### 7.8 Data Management

- Full JSON export of all local data, stored in the cloud for redundancy.
- Restore from a cloud backup, scoped to the signed-in account.
- Clear all local data, likewise scoped to the signed-in account.
- Profile photograph upload to cloud storage.
- Three-way theme selector offering light, dark and system themes, persisted across sessions.

---

## 8. Key Design Decisions

### 8.1 Local-First Architecture

Using SQLite as the primary data store, rather than querying Supabase on every screen load, ensures the application remains fully functional without a network connection. Supabase is used for authentication, which inherently requires connectivity, for backup, and for coordination between users. This trade-off suits a health application where reliability matters more than instantaneous multi-device synchronisation. A patient in a clinic with poor reception can still log a dose.

### 8.2 Asymmetric Search and the Prevention of Patient Enumeration

Patients search for clinicians using partial name matching, but clinicians cannot search for patients in the same way. This asymmetry is deliberate.

An account's role in PillPal is self-declared. Open patient search would therefore allow anyone to register as a clinician and browse a directory of real patients together with their contact details. Because the association between an identified person and a medical application is itself sensitive personal data under regimes such as Nigeria's NDPR, and internationally under GDPR and HIPAA, such a directory would constitute a serious privacy failure.

The design distinguishes **browsing** from **lookup**. Clinicians are semi-public professionals advertising a practice, so partial-name search of clinicians is appropriate. Patients are found only by an exact username that the patient chooses to disclose, enforced inside a `SECURITY DEFINER` database function which returns at most one row and refuses callers who are not clinicians. Consent is preserved in both directions, because the recipient of a request always decides whether to accept it.

### 8.3 Authorisation in the Database, Not the Client

Every cross-user rule is expressed as a Row Level Security policy. A clinician can read a patient's medications only where an active connection row exists, and this is evaluated by PostgreSQL on every query. Had these rules lived in Dart, they would protect only the interface, and anyone able to read the application's public key could bypass them with a direct API call. Placing them in the database means the client can be treated as untrusted, which is the correct assumption for medical data.

### 8.4 Shared Device Behaviour

Signing out does not erase the local database, so a returning user retains offline access to their own records. Because more than one account may consequently hold data on a single device, all local reads and deletes are scoped by user ID, and both "Clear All Data" and "Restore from Cloud" affect only the signed-in account. Scheduled notifications are device-wide rather than per-account, so they are cancelled at sign-out and rebuilt for whoever signs in next.

### 8.5 Timezone-Correct Notifications and Storage

A common defect in notification implementations is defaulting to UTC when scheduling future events, causing reminders to fire at the wrong time. PillPal explicitly resolves the device's local IANA timezone and passes it to the scheduling library before any notification is scheduled.

The same class of error applies to storage. PostgreSQL `timestamptz` columns interpret a timestamp string with no offset as UTC, so sending a local time silently shifts every value by the device's offset. All timestamps sent to the remote database are therefore converted to UTC first, which keeps appointment times and dose histories accurate for users outside UTC.

### 8.6 Single Codebase, Two Platforms

Flutter was chosen over native Android and iOS development to maximise development efficiency and ensure consistent behaviour across platforms. A single Dart codebase produces both the Android package and the iOS build, while still permitting platform-specific configuration such as Android exact-alarm permissions and iOS notification categories.

---

## 9. Project Structure

```
lib/
├── core/
│   ├── theme/app_theme.dart            Light and dark theme definitions
│   └── utils/error_helper.dart         Converts technical errors to friendly messages
├── models/
│   ├── user_profile.dart               Identity, role, username, clinical profile
│   ├── medication.dart
│   ├── medication_log.dart
│   ├── doctor_appointment.dart
│   ├── doctor_patient_connection.dart  Consent record between the two roles
│   ├── doctor_notification.dart        Clinical alert
│   └── refill_request.dart
├── screens/
│   ├── login_screen.dart
│   ├── signup_screen.dart
│   ├── email_verification_screen.dart
│   ├── reset_password_screen.dart
│   ├── profile_setup_screen.dart       Role selection and profile capture
│   ├── home_screen.dart                Patient home, emergency control, sync
│   ├── medications_list_screen.dart
│   ├── add_medication_screen.dart
│   ├── adherence_tracking_screen.dart
│   ├── appointments_screen.dart
│   ├── connect_doctor_screen.dart      Patient view of clinician connections
│   ├── doctor_dashboard_screen.dart    Clinician home, alerts, refills
│   ├── patient_detail_screen.dart      Per-patient statistics, notes, controls
│   ├── prescribe_medication_screen.dart
│   └── settings_screen.dart
├── services/
│   ├── auth_service.dart               Supabase authentication and profile
│   ├── database_service.dart           SQLite schema and CRUD
│   ├── notification_service.dart       Scheduled and instant notifications
│   └── doctor_patient_service.dart     All coordination features
└── main.dart                           Entry point, theme notifier, AuthGate

supabase/
├── migrations/                         Ten versioned schema migrations
├── seed/                               Idempotent test data
├── inspect_db.sql                      Schema inspection queries
└── config.toml                         Supabase CLI configuration

.github/workflows/
└── supabase-migrations.yml             Applies migrations on push to main
```

---

## 10. Development and Deployment Workflow

Database schema changes are never applied by hand. Each change is written as a timestamped SQL migration file and committed to the repository. On every push to `main` that touches the migrations or seed directories, a GitHub Actions workflow installs the Supabase CLI, links to the project and applies any outstanding migrations.

This yields three benefits appropriate to a project of this scale. The schema is reproducible, so a fresh Supabase project can be brought to the current state by replaying the migrations in order. Changes are reviewable, because each one is a readable SQL file in version history. Deployment is repeatable, removing the risk of a schema that exists only in one developer's dashboard, which is precisely the failure this project recovered from earlier in its development.

The workflow authenticates using three repository secrets: `SUPABASE_ACCESS_TOKEN`, `SUPABASE_PROJECT_ID` and `SUPABASE_DB_PASSWORD`. The database password is supplied as a separate secret rather than embedded in a connection URL, which avoids the character-escaping failures that arise when passwords containing reserved URI characters are placed inside a connection string.

---

## 11. Setup and Configuration

### 11.1 Running the Application

1. Install the Flutter SDK, version 3.8 or later, from https://docs.flutter.dev/get-started/install
2. Clone the repository and open it in Android Studio or Visual Studio Code.
3. Run `flutter pub get` in the project root.
4. Connect an Android device or emulator running Android 8.0 or later, or an iOS simulator.
5. Run `flutter run`.

### 11.2 Android Permissions

The following are already declared in `AndroidManifest.xml`:

| Permission | Purpose |
|---|---|
| `INTERNET` | Communication with Supabase |
| `POST_NOTIFICATIONS` | Display notifications on Android 13 and later |
| `SCHEDULE_EXACT_ALARM`, `USE_EXACT_ALARM` | Fire reminders at precise times |
| `USE_FULL_SCREEN_INTENT` | Alarm-style reminders that wake the screen |
| `RECEIVE_BOOT_COMPLETED` | Reschedule reminders after a restart |
| `VIBRATE` | Reminder vibration |
| `READ_EXTERNAL_STORAGE` | Select prescription photographs |

On Android 14 and later the full-screen intent permission is revoked by default, so the application requests it when the user enables alarm-style reminders.

### 11.3 Connecting a Supabase Project

1. Create a project at https://supabase.com and record its URL and publishable key.
2. Add the three secrets listed in section 10 to the GitHub repository, under Settings, then Secrets and variables, then Actions.
3. Update the `Supabase.initialize` call in `lib/main.dart` with the project URL and publishable key.
4. Push to `main`, which triggers the workflow and creates the full schema.

The publishable key is designed to be public and is safe to commit. All protection is provided by Row Level Security rather than by key secrecy.

### 11.4 Configuring Transactional Email

Supabase restricts its built-in email sender on the free tier, both in volume and in recipients, and disables template customisation, which the one-time code flow requires. A custom SMTP provider is therefore mandatory.

Gmail SMTP is used in this project because it activates immediately and requires no domain ownership. Configure it under Project Settings, Authentication, SMTP Settings:

| Field | Value |
|---|---|
| Host | `smtp.gmail.com` |
| Port | `587` |
| Username | The full Gmail address |
| Password | A 16-character Google app password, entered with no spaces |
| Sender email | The same Gmail address, which Gmail requires to match |

An app password requires 2-Step Verification to be enabled on the Google account. Under Authentication settings, the email OTP length should be set to 6 and the minimum password length to 8, matching the validation performed in the application.

---

## 12. Testing and Quality Assurance

The project was validated through several complementary approaches.

**Static analysis.** The Dart analyser is run after every change and the codebase reports no issues, with linting supplied by `flutter_lints`.

**Direct API verification.** Because authorisation lives in the database, several behaviours were verified by calling the REST API directly with real user tokens rather than only through the interface. This confirmed that a clinician can read the medications of a connected patient but not those of an unconnected one, that patient name joins resolve correctly under the profile policies, that the full refill cycle progresses from request through approval to patient acknowledgement, and that the username lookup returns an exact match while rejecting a partial one.

**Structured code review.** A line-by-line audit of every screen, service and model was carried out before submission. It identified defects across several categories, including navigation flows that could trap a user, timestamps corrupted by timezone handling, an unscoped delete capable of destroying a second account's data on a shared device, notification leakage between accounts on the same device, and a medication editor that silently reactivated a discontinued prescription. All findings were corrected.

**Manual end-to-end testing** covered registration through email verification and profile setup, the medication lifecycle, both reminder styles, the connection lifecycle in both directions, remote prescribing, the refill cycle, role switching and offline operation.

---

## 13. Limitations and Future Work

**Clinician credentials are not verified.** The doctor role is self-declared. The privacy model in section 8.2 was designed specifically to limit the consequences, since an unverified clinician can still only reach a patient who has explicitly accepted them, but a production deployment would require verification against a medical register before granting the role.

**Alerts are delivered on application launch rather than pushed.** Clinical alerts appear when the clinician's application next opens or resumes. Genuine push delivery to a closed application would require Firebase Cloud Messaging and a server component, which was outside the scope of this project. This is most consequential for the emergency alert, which is documented as an adjunct to, and never a replacement for, contacting emergency services directly.

**Local data is not encrypted at rest.** The SQLite database relies on the operating system's application sandbox. A production build handling highly sensitive records would encrypt the local database, for instance with SQLCipher, and key it per user.

**Multi-device synchronisation is partial.** The local-first design means a patient using two devices does not see immediate convergence, since the cloud copy exists for clinician visibility and backup rather than as a full replication layer.

**Alarm-style reminders behave differently on iOS.** Apple does not permit third-party applications to wake the screen in the way Android's full-screen intent allows, so alarm mode on iOS presents a time-sensitive alert with sound rather than a full-screen alarm.

**Adherence inference is approximate.** A missed dose is inferred from the absence of a log entry, which cannot distinguish a dose that was taken but not recorded from one genuinely missed. This is an inherent limitation of self-reported adherence data.

---

## 14. How PillPal Solves the Problem

| Challenge | PillPal Solution |
|---|---|
| Patients forget to take medication | Timezone-accurate reminders at user-defined times, with a "Mark as Taken" action directly on the notification and an optional screen-waking alarm mode |
| No visibility into adherence patterns | Dashboard with streak count, seven and thirty-day adherence rates, a weekly trend chart and a colour-coded history calendar |
| Clinicians cannot see adherence between appointments | Connected clinicians view per-patient adherence rate, streak, missed dose count and recent dose activity |
| Patients run out of medication unnoticed | Automatic low-stock alerts to connected clinicians, plus a one-tap refill request with an approval workflow |
| Prescriptions cannot be adjusted between visits | Clinicians prescribe, pause, resume and discontinue remotely, and the patient's reminders update accordingly |
| Fear of data loss | Local SQLite guarantees offline access, and a full JSON export is retained in the cloud |
| Managing several medications is confusing | Each medication carries its own schedule, reminders, pill count and status, all searchable and filterable |
| Missed appointments | Automatic reminders twenty-four hours and one hour beforehand, with appointments mirrored to the clinician |
| Medical emergencies | An emergency control alerts every connected clinician with the patient's emergency contact details |
| Sharing health data feels risky | Every connection requires explicit consent, patients may disconnect at any time, and clinicians cannot search for patients they do not already know |
| Poor usability in low light | Full dark mode support, persisted across sessions |

---

## 15. Conclusion

PillPal demonstrates that mobile technology can make a meaningful difference to medication adherence, both by supporting the patient directly and by restoring the clinician's visibility between appointments. Combining Flutter's cross-platform efficiency, Supabase's managed backend, timezone-correct local notifications and a local-first SQLite data layer, the application delivers a reliable tool that addresses the practical causes of non-adherence.

The second version's contribution is the coordination layer. By modelling the doctor-patient relationship as an explicit, revocable consent record, and by enforcing every access rule inside the database rather than the client, the project shows that clinical usefulness and patient privacy are complementary rather than opposed goals. The decision to permit exact-username lookup while refusing open patient search is the clearest expression of that principle.

The project exercises a broad range of software engineering competencies, including mobile interface design, client-server architecture, secure authentication, background notification scheduling, offline-first data management, database-level authorisation modelling, schema migration and continuous deployment. Taken together it represents a comprehensive application of final-year computing skills to a real and consequential problem domain.
