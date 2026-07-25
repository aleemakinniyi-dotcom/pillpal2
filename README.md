# PillPal — Cross-Platform Mobile Application for Smart Medication Reminders and Adherence Tracking

**Final Year Project Documentation**
**Author:** Aleem
**Institution:** Ladoke Akintola University of Technology (LAUTECH)
**Version:** 1.0.0

---

## Abstract

PillPal is a cross-platform mobile application developed to address the widespread problem of poor medication adherence. The application leverages modern mobile technologies to provide intelligent, context-aware medication reminders, detailed adherence analytics, and secure cloud-backed data management. Built using the Flutter framework and integrated with Supabase as its backend-as-a-service provider, PillPal delivers a seamless, reliable experience on both Android and iOS from a single codebase. Version 2.0 extends the platform with a doctor-patient module, allowing clinicians to monitor adherence, receive low-stock alerts, and prescribe medications directly into a patient's medication list.

---

## 1. Introduction

Medication non-adherence is a significant global health challenge. Studies estimate that approximately 50% of patients with chronic conditions do not take their medications as prescribed, resulting in preventable disease progression, hospital readmissions, and increased healthcare costs. The issue is particularly prevalent among elderly patients, patients managing multiple medications simultaneously, and patients with complex dosing schedules.

PillPal addresses this problem by placing an intelligent medication management assistant directly in the user's pocket. The app removes common barriers to adherence — forgetting to take medication, confusion about schedules, loss of track of supply — by providing timely push notifications, visual adherence tracking, and a clean, intuitive interface designed for users of all ages and technical abilities.

---

## 2. Problem Statement

Many patients, especially those managing chronic illnesses such as hypertension, diabetes, HIV, and epilepsy, struggle to consistently take their medications at the right times, in the right doses, and for the full prescribed duration. Existing paper-based methods (pill organisers, written schedules) are passive and provide no reminders. Generic calendar apps are not purpose-built for medication management and lack adherence analytics.

There is a clear need for a dedicated, easy-to-use mobile solution that:
- Sends smart, timely reminders for each medication.
- Tracks whether medications are actually taken.
- Provides analytics to help users and healthcare providers identify adherence patterns.
- Stores health data securely with cloud backup.
- Works reliably even when the user has limited internet access.

---

## 3. Aim and Objectives

**Aim:** To design and develop a cross-platform mobile application that improves medication adherence through intelligent reminders and data-driven adherence tracking.

**Objectives:**
1. Implement a secure user authentication system with email verification and role selection (patient or doctor).
2. Enable patients to register and manage multiple medications with customisable reminder schedules.
3. Develop a real-time local notification system that fires accurate, timezone-aware reminders even when the device is idle.
4. Build an adherence tracking module that computes and visualises daily, weekly, and monthly adherence rates.
5. Integrate a doctor appointment management module with automatic pre-appointment reminders.
6. Implement a local-first data storage strategy using SQLite, with Supabase as the cloud synchronisation and backup layer.
7. Design an accessible, responsive UI that supports both light and dark themes, with no em dashes in user-visible text for cross-platform font compatibility.
8. Build a doctor-patient connection system: patients search for and connect to their doctor; doctors accept or decline requests.
9. Allow doctors to prescribe medications directly into a patient's active medication list.
10. Alert connected doctors when a patient's pill count falls below 7 or when consecutive missed doses are recorded.

---

## 4. System Architecture

PillPal follows a **local-first architecture** — meaning all core data is stored on the device in a local SQLite database, allowing the app to function fully offline. Supabase (PostgreSQL-based backend-as-a-service) serves as the authentication provider and cloud backup layer.

```
┌─────────────────────────────────────────────┐
│                  Flutter App                │
│  ┌──────────────┐    ┌────────────────────┐ │
│  │  UI Layer    │    │  Service Layer          │ │
│  │  (Screens)   │◄──►│  - AuthService          │ │
│  │              │    │  - DatabaseService      │ │
│  └──────────────┘    │  - NotificationService  │ │
│                      │  - DoctorPatientService │ │
│                      └─────────────────────────┘ │
│  ┌──────────────────────────────────────────┐    │
│  │          Data Layer                      │    │
│  │  Local:  SQLite (sqflite)                │    │
│  │  Remote: Supabase (PostgreSQL + RLS)     │    │
│  └──────────────────────────────────────────┘    │
└──────────────────────────────────────────────────┘
         │                        │
  Flutter Local             Supabase Cloud
  Notifications             - Auth (JWT)
  (timezone-aware)          - user_profiles (role: patient/doctor)
                            - doctor_patient_connections
                            - patient_medications (synced)
                            - doctor_notifications
```

---

## 5. Technology Stack

| Layer | Technology | Justification |
|---|---|---|
| Frontend Framework | Flutter (Dart) | Single codebase for Android & iOS; high performance; rich widget ecosystem |
| Backend / Auth | Supabase | Managed PostgreSQL; built-in JWT auth; row-level security; free tier available |
| Local Database | SQLite via `sqflite` | Offline-first storage; fast queries; no network dependency for core features |
| Push Notifications | `flutter_local_notifications` | Supports exact alarm scheduling; works with app killed/idle |
| Timezone Handling | `flutter_timezone` + `timezone` | Ensures reminders fire at the correct local time regardless of timezone |
| State Management | `ValueNotifier` (Flutter built-in) | Lightweight; sufficient for theme switching; no extra dependencies |
| Charting | `fl_chart` | Smooth, customisable adherence charts |
| Calendar Widget | `table_calendar` | Interactive calendar for visualising adherence history |
| Preferences | `shared_preferences` | Persists user settings (theme) across sessions |

---

## 6. Database Design

### 6.1 Local Database (SQLite — `pillpal.db`)

The local database is the primary data store. It is created automatically on first launch at the device's default SQLite path.

**Table: `user_profile`**
| Column | Type | Notes |
|---|---|---|
| id | TEXT PK | Matches Supabase auth user ID |
| email | TEXT | User email |
| name | TEXT | Full name |
| username | TEXT | Unique handle, generated server-side |
| role | TEXT | patient / doctor |
| specialty | TEXT | Doctors only, optional |
| clinic | TEXT | Doctors only, optional |
| age | INTEGER | Optional |
| medical_conditions | TEXT | Free text, optional |
| allergies | TEXT | Free text, optional |
| emergency_contact | TEXT | Contact name, optional |
| emergency_contact_phone | TEXT | Phone number, optional |
| created_at | TEXT | ISO 8601 datetime |
| updated_at | TEXT | ISO 8601 datetime |

**Table: `medications`**
| Column | Type | Notes |
|---|---|---|
| id | TEXT PK | `{userId}_{timestamp}` |
| user_id | TEXT | Foreign key to user_profile |
| name | TEXT | Medication name |
| dosage | TEXT | e.g. "500mg", "2 tablets" |
| type | TEXT | Tablet, Capsule, Liquid, etc. |
| schedule | TEXT | Daily, Weekly, etc. |
| reminder_times | TEXT | JSON array of "HH:MM" strings |
| start_date | TEXT | ISO 8601 |
| end_date | TEXT | ISO 8601, nullable |
| total_pills | INTEGER | Nullable |
| remaining_pills | INTEGER | Decremented on each "taken" log |
| prescription_image_path | TEXT | Local file path, nullable |
| notes | TEXT | Nullable |
| status | TEXT | active / paused / completed |
| prescribed_by | TEXT | Doctor user ID, null if self-entered |
| created_at | TEXT | ISO 8601 |
| updated_at | TEXT | ISO 8601 |

**Table: `medication_logs`**
| Column | Type | Notes |
|---|---|---|
| id | TEXT PK | `{medicationId}_{timestamp}` |
| user_id | TEXT | |
| medication_id | TEXT | |
| medication_name | TEXT | Denormalised for display |
| scheduled_time | TEXT | ISO 8601 |
| taken_time | TEXT | ISO 8601, nullable |
| status | TEXT | taken / missed / skipped |
| notes | TEXT | Nullable |
| created_at | TEXT | ISO 8601 |

**Table: `doctor_appointments`**
| Column | Type | Notes |
|---|---|---|
| id | TEXT PK | |
| user_id | TEXT | |
| doctor_name | TEXT | |
| specialty | TEXT | |
| appointment_date | TEXT | ISO 8601 |
| location | TEXT | |
| notes | TEXT | Nullable |
| reminder_set | INTEGER | 1 = true, 0 = false |
| created_at | TEXT | ISO 8601 |
| updated_at | TEXT | ISO 8601 |

**Table: `app_settings`**
| Column | Type | Notes |
|---|---|---|
| key | TEXT PK | Setting key |
| value | TEXT | Setting value |

---

### 6.2 Remote Database (Supabase — PostgreSQL)

The remote schema is managed entirely through versioned migration files in
`supabase/migrations/`, applied automatically by GitHub Actions on every push
to `main`. **Every table has Row Level Security enabled**, so access rules are
enforced by the database itself rather than by the app; a user hitting the API
directly is subject to the same restrictions as the UI.

**Table: `user_profiles`** — identity, role, and profile data for both roles.

| Column | Type | Notes |
|---|---|---|
| id | text PK | Matches `auth.uid()` |
| email, name | text | Required |
| username | text NOT NULL | Unique (case-insensitive index), auto-generated |
| role | text | `patient` / `doctor`, default `patient` |
| specialty, clinic | text | Doctors only |
| age, medical_conditions, allergies | | Patient medical context |
| emergency_contact, emergency_contact_phone | text | Used by the panic feature |
| avatar_url | text | Public URL from the `avatars` bucket |
| backup | text | JSON export of the full local database |

RLS: users read and write only their own row; any authenticated user may read
profiles where `role = 'doctor'` (doctor search); doctors may additionally read
the profiles of patients they have a pending or active connection with.

**Table: `doctor_patient_connections`** — the consent record linking the two roles.

| Column | Notes |
|---|---|
| doctor_id, patient_id | Unique together |
| status | `pending` / `active` / `declined` / `removed` / `removed_by_doctor` |
| initiated_by | `patient` / `doctor`, so each side sees only requests it must act on |
| doctor_notes | Private clinical notes kept by the doctor |

RLS: patients have full control of their own connections; doctors may read
their own, update the status, and insert new requests only as themselves with
`initiated_by = 'doctor'`.

**Table: `patient_medications`** — a synced mirror of the patient's local
medications so doctors can view and manage them.

RLS: patients have full control of their own rows; doctors may read, insert
(prescribe), and update (pause/resume/stop) rows belonging to patients with an
**active** connection only.

**Table: `patient_medication_logs`** — synced dose history powering the doctor's
adherence statistics. Same RLS shape: patient owns, actively connected doctor reads.

**Table: `doctor_notifications`** — alert feed for doctors.
Types: `low_stock`, `missed_doses`, `appointment`, `panic`.

**Table: `refill_requests`** — patient-initiated refill asks with
`pending` / `approved` / `denied` status and an `acknowledged` flag so each
outcome is surfaced to the patient exactly once.

**Table: `shared_appointments`** — appointments the patient booked with a
connected doctor, mirrored so the doctor sees an upcoming list.

**Storage bucket: `avatars`** — public read; users may only write to a folder
matching their own user ID.

**Function: `find_patient_by_username(text)`** — the only way a doctor can
locate a patient. Declared `SECURITY DEFINER` so it can see rows RLS would
otherwise hide, but deliberately constrained: it matches the **complete**
username only (no partial or fuzzy matching), returns **at most one row**, and
answers only callers whose own profile has `role = 'doctor'`. This prevents
patient enumeration while still supporting the clinical workflow. See §8.

---

## 7. Core Features

### 7.1 Authentication
- Email/password registration with mandatory email verification.
- Secure JWT-based session management via Supabase Auth.
- Password reset via email link.
- Automatic session restoration on app restart.

### 7.2 Medication Management
- Add, edit, and delete medications with full details (name, dosage, type, schedule, notes, prescription image).
- Status management: Active → Paused → Completed.
- Pill count tracking with automatic decrement on each dose logged.
- Search and filter (All / Active / Paused / Completed).

### 7.3 Smart Notifications
- Timezone-aware scheduled notifications using the device's actual local timezone (not UTC).
- Daily repeating reminders for each medication at user-defined times.
- Notification action buttons: "Mark as Taken" and "Snooze 10 min".
- Appointment reminders: 24 hours before and 1 hour before the appointment.
- Notifications persist across device restarts (exact alarm mode).

### 7.4 Adherence Tracking
- One-tap "Mark as Taken" from the home screen.
- Real-time adherence rate calculation (7-day and 30-day windows).
- Streak counter: consecutive days with at least one medication taken.
- Interactive calendar view showing medication log history.
- Line chart showing daily adherence percentage over the past 7 days.

### 7.5 Doctor Appointments
- Schedule appointments with doctor name, specialty, date, time, and location.
- Automatic reminder notifications scheduled at creation.
- Upcoming and past appointment sections, sorted chronologically.

### 7.6 Profile & Settings
- User profile with medical conditions, allergies, and emergency contact.
- Profile editing via a clean bottom sheet (no cluttered inline forms).
- Three-way theme selector: Light / Dark / System.
- Theme preference persisted locally and applied immediately without restart.
- **Export & Backup**: generates a full JSON export of all local data, shares it as a file, and simultaneously saves it to the `backup` column in Supabase for cloud redundancy.
- **Import**: restore data from a previously exported JSON file.
- **Account mode switching**: a user can switch between patient and doctor mode from Settings. The two modes store fully separate data (patient data is keyed by the user's ID in medications and logs; doctor data is keyed by the same ID in the connections and notifications tables), so switching hides one dataset and shows the other without deleting anything. While in patient mode a doctor is hidden from doctor search, but existing patient connections remain intact.

### 7.7 Doctor-Patient Module (v2)
- Two account roles chosen at profile setup: **Patient** or **Doctor**.
- Patients search for doctors by name or email and send connection requests; doctors accept or decline from their dashboard.
- Connected doctors see the patient's active medications, including remaining pill counts, synced from the patient's device to the `patient_medications` table.
- Doctors prescribe medications directly into a connected patient's list (`prescribed_by` records the prescriber).
- Automatic **low-stock alerts** notify the doctor when a connected patient's medication drops to 7 pills or fewer.
- Doctors control which patient alerts they see via a dedicated **Patient Alerts** section in Settings (low stock, missed doses); preferences are stored on-device and filter the dashboard alert feed.
- Doctors see **per-patient adherence stats**: 30-day adherence rate, current streak, missed-dose count, and a recent activity feed, powered by a synced copy of the patient's medication logs.
- Declined connection requests are shown to the patient with the option to re-request or dismiss.
- When a doctor removes a patient, the patient sees the connection under an **Ended** section (with reconnect/dismiss options) instead of the doctor silently disappearing; access to the patient's data is revoked server-side the moment the connection ends.
- **Refill requests**: low-stock medications show a one-tap refill request on the patient home screen; requests appear on the doctor dashboard with Approve/Deny actions, and the outcome is surfaced to the patient on next open.
- **Missed-dose alerts fire automatically**: when a medication goes 2+ consecutive days without a logged dose, connected doctors are alerted (throttled to once per day per medication).
- Doctors receive a **device notification** when new patient alerts arrive on their dashboard.
- Doctor profiles carry **specialty and clinic**, shown in patient search results in place of the raw email address.
- Every account has a **unique username**, so patients and doctors with identical names remain distinguishable. Usernames are generated server-side from the display name with a collision counter and can be edited later.
- **Doctors can add patients** by looking up an exact username the patient shares with them. The patient must approve the request before any data is visible.
- Reminder schedules are honoured correctly: **Weekly** repeats on the start date's weekday, and **Every other day** schedules 30 days of alternating one-shot reminders refreshed on every app open.
- Doctors see the patient's **medical information** (age, conditions, allergies, emergency contact) on the patient detail screen, and keep **private clinical notes** per patient.
- Doctors can **pause, resume, or stop** any visible medication remotely; the patient's app applies the change (and reschedules or cancels reminders) on next open.
- Appointments booked with a connected doctor are **mirrored to the doctor's dashboard** as an upcoming-appointments list and removed when the patient deletes them.
- **Panic button**: a patient in an emergency taps the red emergency icon on the home screen; after confirmation, every connected doctor receives a high-priority alert carrying the patient's emergency contact details.
- All cross-user access is enforced server-side with PostgreSQL Row Level Security: a doctor can only read data of patients with an active connection, and patients control connections entirely.

### 7.8 Auth Flow Hardening
- Unverified users who sign in are routed to the verification screen and a fresh OTP is automatically re-sent.
- Signing up with an already-verified email is detected (via Supabase's anti-enumeration response) and routed to sign-in instead of a dead-end verification screen.
- Auth emails are delivered through custom SMTP (Brevo), which is required on the Supabase free tier for OTP-code templates and unrestricted recipients.

---

## 8. Key Design Decisions

### Local-First Architecture
The decision to use SQLite as the primary data store — rather than querying Supabase on every screen load — ensures the app remains fully functional offline. Supabase is used for authentication (which requires the internet) and as a backup layer. This trade-off is appropriate for a health app where real-time multi-device sync is not a priority, but reliability is.

### Shared-Device Behaviour
Signing out does not erase the local database, so a returning user keeps
offline access to their own records. Because more than one account may
therefore have data on a single device, all local reads and deletes are scoped
by user ID: "Clear All Data" and "Restore from Cloud" affect only the signed-in
account. Scheduled notifications are device-wide rather than per-account, so
they are cancelled on sign-out and rebuilt for whoever signs in next, which
prevents one user's medication names appearing on another user's lock screen.
A production build handling highly sensitive data might instead encrypt the
local database per user; that trade-off is noted in §10.

### Asymmetric Search: Preventing Patient Enumeration
Patients search for doctors by name using partial matching, but doctors cannot
search for patients the same way. This asymmetry is deliberate. A doctor account
in PillPal is self-declared, so open patient search would let anyone register as
a doctor and browse a directory of real patients and their email addresses.
Because the association between a person and a medical app is itself sensitive
personal data under regimes such as Nigeria's NDPR (and GDPR/HIPAA
internationally), such a directory would be a serious privacy failure.

The chosen design distinguishes **browsing** from **lookup**. Doctors are
semi-public professionals advertising a practice, so partial-name search of
doctors is appropriate. Patients are found only by an **exact username** the
patient chooses to share, enforced in a `SECURITY DEFINER` database function
that returns at most one row and refuses non-doctor callers. Consent is
preserved in both directions: whoever receives the request decides whether to
accept it. A production deployment would additionally verify doctor credentials
before granting the role; this is documented as future work in §10.

### Single Codebase, Two Platforms
Flutter was chosen over native Android/iOS development to maximise development efficiency and ensure identical behaviour across platforms. A single Dart codebase produces both the Android APK and the iOS IPA, while still allowing platform-specific configuration (e.g. notification permissions, exact alarm permissions on Android 12+).

### Timezone-Correct Notifications
A critical bug in many notification implementations is defaulting to UTC when scheduling future notifications, causing reminders to fire at the wrong time. PillPal explicitly resolves the device's local IANA timezone using the `flutter_timezone` package and passes it to the `timezone` library before scheduling any notifications.

---

## 9. Project Structure

```
lib/
├── core/
│   ├── theme/
│   │   └── app_theme.dart        # Light and dark MaterialTheme definitions
│   └── utils/
│       └── error_helper.dart     # Converts technical errors to friendly messages
├── models/
│   ├── medication.dart
│   ├── medication_log.dart
│   ├── doctor_appointment.dart
│   └── user_profile.dart
├── screens/
│   ├── login_screen.dart
│   ├── signup_screen.dart
│   ├── email_verification_screen.dart
│   ├── profile_setup_screen.dart
│   ├── home_screen.dart
│   ├── medications_list_screen.dart
│   ├── add_medication_screen.dart
│   ├── adherence_tracking_screen.dart
│   ├── appointments_screen.dart
│   └── settings_screen.dart
├── services/
│   ├── auth_service.dart         # Supabase Auth wrapper
│   ├── database_service.dart     # SQLite CRUD operations
│   └── notification_service.dart # Scheduled & instant notifications
└── main.dart                     # App entry point, theme notifier, auth gate
```

---

## 10. How to Run

1. **Install Flutter** (SDK ≥ 3.8): https://docs.flutter.dev/get-started/install
2. Clone the project or open in Android Studio / VS Code.
3. Run `flutter pub get` in the project root.
4. Connect an Android device or emulator (Android 8.0+) or iOS simulator.
5. Run `flutter run`.

**Android permissions required** (already configured in `AndroidManifest.xml`):
- `RECEIVE_BOOT_COMPLETED` — reschedule notifications after reboot
- `SCHEDULE_EXACT_ALARM` — fire notifications at precise times
- `POST_NOTIFICATIONS` — display notifications (Android 13+)

---

## 11. Supabase Configuration

The app is configured to connect to a Supabase project. The connection details are initialised in `main.dart`:
```dart
await Supabase.initialize(
  url: 'https://litaznfqrralwjcjqjnq.supabase.co',
  anonKey: '...',
);
```

Row-level security should be enabled on the `user_profiles` table so users can only read and write their own records:
```sql
-- Enable RLS
ALTER TABLE user_profiles ENABLE ROW LEVEL SECURITY;

-- Policy: users can only access their own row
CREATE POLICY "Users can manage their own profile"
ON user_profiles FOR ALL
USING (auth.uid() = id);
```

---

## 12. How PillPal Solves the Problem

| Challenge | PillPal Solution |
|---|---|
| Patients forget to take medication | Timezone-accurate push notifications at user-defined times, with "Mark as Taken" action directly from the notification |
| No visibility into adherence patterns | Dashboard with streak count, 7/30-day adherence rate, weekly line chart, and a colour-coded calendar |
| Fear of data loss | Local SQLite ensures offline access; Supabase backup column stores a full JSON export in the cloud |
| Managing multiple medications is confusing | Each medication has its own schedule, reminders, pill count, and status — all searchable and filterable |
| Missed doctor appointments | Automatic reminder notifications 24 hours and 1 hour before every appointment |
| App feels unusable in low light | Full dark mode support, persisted across sessions |

---

## 13. Conclusion

PillPal demonstrates that mobile technology can make a meaningful difference in healthcare adherence. By combining Flutter's cross-platform efficiency, Supabase's managed cloud backend, timezone-correct local notifications, and a local-first SQLite data layer, the application delivers a reliable, user-friendly tool that directly addresses the root causes of medication non-adherence.

The project showcases key software engineering competencies including: mobile UI/UX design, client-server architecture, secure authentication, real-time notification scheduling, offline-first data management, and cloud data backup strategies — making it a comprehensive demonstration of final-year computing skills applied to a real and impactful problem domain.

---

*PillPal — "Never miss a dose."*
