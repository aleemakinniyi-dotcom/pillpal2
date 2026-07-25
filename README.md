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

**Table: `user_profiles`**
```sql
create table public.user_profiles (
  id uuid not null references auth.users(id),
  email text not null,
  name text not null,
  age integer null,
  medical_conditions text null,
  allergies text null,
  emergency_contact text null,
  emergency_contact_phone text null,
  backup text null,          -- JSON string: full data export / backup
  created_at timestamptz null default now(),
  updated_at timestamptz null default now(),
  constraint user_profiles_pkey primary key (id)
);
```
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
