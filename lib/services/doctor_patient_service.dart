import 'dart:convert';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/doctor_notification.dart';
import '../models/doctor_patient_connection.dart';
import '../models/medication.dart';
import '../models/medication_log.dart';
import '../models/refill_request.dart';
import '../models/user_profile.dart';

class DoctorPatientService {
  DoctorPatientService._();
  static final instance = DoctorPatientService._();

  SupabaseClient get _db => Supabase.instance.client;

  // ── Doctor search ────────────────────────────────────────────

  Future<List<UserProfile>> searchDoctors(String query) async {
    final rows = await _db
        .from('user_profiles')
        .select()
        .eq('role', 'doctor')
        .or('name.ilike.%$query%,email.ilike.%$query%')
        .limit(20);
    return (rows as List).map((r) => UserProfile.fromJson(r)).toList();
  }

  // ── Connections ───────────────────────────────────────────────

  /// Patient requests a connection to a doctor.
  Future<void> requestConnection(String doctorId) async {
    final patientId = _db.auth.currentUser!.id;
    await _db.from('doctor_patient_connections').upsert({
      'doctor_id': doctorId,
      'patient_id': patientId,
      'status': 'pending',
      'initiated_by': 'patient',
      'updated_at': DateTime.now().toIso8601String(),
    }, onConflict: 'doctor_id,patient_id');
  }

  /// Looks up a patient by their exact username. Returns null when there
  /// is no match. Backed by a SECURITY DEFINER function that only ever
  /// returns a single exact match to a doctor, so patients cannot be
  /// enumerated by browsing or partial search.
  Future<Map<String, dynamic>?> findPatientByUsername(String username) async {
    final rows = await _db.rpc('find_patient_by_username',
        params: {'p_username': username.trim()});
    final list = (rows as List?) ?? [];
    return list.isEmpty ? null : list.first as Map<String, dynamic>;
  }

  /// Doctor requests a connection to a patient they looked up by username.
  /// The patient must still accept before any data is shared.
  Future<void> requestConnectionToPatient(String patientId) async {
    final doctorId = _db.auth.currentUser!.id;
    final existing = await _db
        .from('doctor_patient_connections')
        .select('id, status')
        .eq('doctor_id', doctorId)
        .eq('patient_id', patientId)
        .maybeSingle();

    if (existing == null) {
      await _db.from('doctor_patient_connections').insert({
        'doctor_id': doctorId,
        'patient_id': patientId,
        'status': 'pending',
        'initiated_by': 'doctor',
      });
      return;
    }
    if (existing['status'] == 'active') {
      throw Exception('You are already connected to this patient.');
    }
    if (existing['status'] == 'pending') {
      throw Exception('A request for this patient is already pending.');
    }
    // Re-open a previously declined or removed connection
    await _db.from('doctor_patient_connections').update({
      'status': 'pending',
      'initiated_by': 'doctor',
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', existing['id'] as String);
  }

  /// Doctor accepts or removes a connection.
  Future<void> updateConnectionStatus(String connectionId, String status) async {
    await _db
        .from('doctor_patient_connections')
        .update({'status': status, 'updated_at': DateTime.now().toIso8601String()})
        .eq('id', connectionId);
  }

  /// Patient removes their connection to a doctor.
  Future<void> removeConnection(String connectionId) async {
    await _db
        .from('doctor_patient_connections')
        .update({'status': 'removed', 'updated_at': DateTime.now().toIso8601String()})
        .eq('id', connectionId);
  }

  /// Fetch all connections for the current patient (with doctor names).
  Future<List<DoctorPatientConnection>> getPatientConnections() async {
    final userId = _db.auth.currentUser!.id;
    final rows = await _db
        .from('doctor_patient_connections')
        .select('*, doctor:user_profiles!doctor_id(name, email, specialty)')
        .eq('patient_id', userId)
        .neq('status', 'removed')
        .order('created_at');
    return (rows as List).map((r) => DoctorPatientConnection.fromJson(r)).toList();
  }

  /// Fetch all connections for the current doctor (with patient names).
  Future<List<DoctorPatientConnection>> getDoctorConnections() async {
    final userId = _db.auth.currentUser!.id;
    final rows = await _db
        .from('doctor_patient_connections')
        .select('*, patient:user_profiles!patient_id(name, email, username)')
        .eq('doctor_id', userId)
        .neq('status', 'removed')
        .order('created_at');
    return (rows as List).map((r) => DoctorPatientConnection.fromJson(r)).toList();
  }

  // ── Patient medications (Supabase copy) ───────────────────────

  /// Sync a patient's medications to Supabase so doctors can see them.
  Future<void> syncMedications(List<Medication> medications) async {
    if (medications.isEmpty) return;
    final now = DateTime.now().toIso8601String();
    final rows = medications.map((m) => {
      'id': m.id,
      'user_id': m.userId,
      'name': m.name,
      'dosage': m.dosage,
      'type': m.type,
      'schedule': m.schedule,
      'reminder_times': jsonEncode(m.reminderTimes),
      'start_date': m.startDate.toIso8601String(),
      'end_date': m.endDate?.toIso8601String(),
      'total_pills': m.totalPills,
      'remaining_pills': m.remainingPills,
      'notes': m.notes,
      'status': m.status,
      'prescribed_by': m.prescribedBy,
      'created_at': m.createdAt.toIso8601String(),
      'updated_at': now,
    }).toList();
    await _db.from('patient_medications').upsert(rows, onConflict: 'id');
  }

  /// Doctor fetches medications for one of their connected patients.
  Future<List<Medication>> getPatientMedications(String patientId) async {
    // active and paused both show (a doctor must see a paused med to be
    // able to resume it); completed meds are history and stay hidden.
    final rows = await _db
        .from('patient_medications')
        .select()
        .eq('user_id', patientId)
        .neq('status', 'completed')
        .order('created_at');
    return (rows as List).map((r) => Medication.fromJson({
      ...r,
      'reminder_times': jsonDecode(r['reminder_times'] as String),
    })).toList();
  }

  /// Patient fetches their own remote medication rows, all statuses.
  /// Used to detect doctor-made changes (new prescriptions, pauses, stops).
  Future<List<Medication>> getMyRemoteMedications() async {
    final userId = _db.auth.currentUser!.id;
    final rows = await _db
        .from('patient_medications')
        .select()
        .eq('user_id', userId)
        .order('created_at');
    return (rows as List).map((r) => Medication.fromJson({
      ...r,
      'reminder_times': jsonDecode(r['reminder_times'] as String),
    })).toList();
  }

  /// Doctor prescribes a medication directly to a patient.
  Future<void> prescribeMedication(Medication medication) async {
    final now = DateTime.now().toIso8601String();
    await _db.from('patient_medications').insert({
      'id': medication.id,
      'user_id': medication.userId,
      'name': medication.name,
      'dosage': medication.dosage,
      'type': medication.type,
      'schedule': medication.schedule,
      'reminder_times': jsonEncode(medication.reminderTimes),
      'start_date': medication.startDate.toIso8601String(),
      'end_date': medication.endDate?.toIso8601String(),
      'total_pills': medication.totalPills,
      'remaining_pills': medication.remainingPills,
      'notes': medication.notes,
      'status': 'active',
      'prescribed_by': _db.auth.currentUser!.id,
      'created_at': now,
      'updated_at': now,
    });
  }

  // ── Patient medication logs (synced for doctor stats) ─────────

  /// Sync recent medication logs to Supabase so connected doctors can
  /// see adherence stats. Idempotent upsert keyed by log id.
  Future<void> syncMedicationLogs(List<MedicationLog> logs) async {
    if (logs.isEmpty) return;
    final rows = logs.map((l) => {
      'id': l.id,
      'user_id': l.userId,
      'medication_id': l.medicationId,
      'medication_name': l.medicationName,
      'scheduled_time': l.scheduledTime.toIso8601String(),
      'taken_time': l.takenTime?.toIso8601String(),
      'status': l.status,
      'notes': l.notes,
      'created_at': l.createdAt.toIso8601String(),
    }).toList();
    await _db.from('patient_medication_logs').upsert(rows, onConflict: 'id');
  }

  /// Doctor fetches a connected patient's recent medication logs.
  Future<List<MedicationLog>> getPatientLogs(String patientId,
      {int days = 30}) async {
    final since =
        DateTime.now().subtract(Duration(days: days)).toIso8601String();
    final rows = await _db
        .from('patient_medication_logs')
        .select()
        .eq('user_id', patientId)
        .gte('scheduled_time', since)
        .order('scheduled_time', ascending: false)
        .limit(500);
    return (rows as List).map((r) => MedicationLog.fromJson(r)).toList();
  }

  // ── Patient profile (doctor view) ─────────────────────────────

  /// Doctor fetches a connected patient's full profile (RLS enforces
  /// the active/pending connection requirement).
  Future<UserProfile?> getPatientProfile(String patientId) async {
    final row = await _db
        .from('user_profiles')
        .select()
        .eq('id', patientId)
        .maybeSingle();
    return row == null ? null : UserProfile.fromJson(row);
  }

  // ── Doctor notes ──────────────────────────────────────────────

  Future<void> saveDoctorNotes(String connectionId, String notes) async {
    await _db.from('doctor_patient_connections').update({
      'doctor_notes': notes.isEmpty ? null : notes,
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', connectionId);
  }

  // ── Shared appointments ───────────────────────────────────────

  /// Patient mirrors an appointment booked with a connected doctor.
  Future<void> shareAppointment({
    required String appointmentId,
    required String doctorId,
    required DateTime appointmentDate,
    required String location,
  }) async {
    final patientId = _db.auth.currentUser!.id;
    await _db.from('shared_appointments').upsert({
      'id': appointmentId,
      'patient_id': patientId,
      'doctor_id': doctorId,
      'appointment_date': appointmentDate.toIso8601String(),
      'location': location,
      'updated_at': DateTime.now().toIso8601String(),
    }, onConflict: 'id');
  }

  Future<void> unshareAppointment(String appointmentId) async {
    await _db.from('shared_appointments').delete().eq('id', appointmentId);
  }

  /// Doctor fetches upcoming shared appointments across all patients.
  Future<List<Map<String, dynamic>>> getDoctorUpcomingAppointments() async {
    final userId = _db.auth.currentUser!.id;
    final rows = await _db
        .from('shared_appointments')
        .select('*, patient:user_profiles!patient_id(name)')
        .eq('doctor_id', userId)
        .gte('appointment_date', DateTime.now().toIso8601String())
        .order('appointment_date')
        .limit(20);
    return (rows as List).cast<Map<String, dynamic>>();
  }

  // ── Remote prescription management ────────────────────────────

  /// Doctor pauses, resumes, or stops a connected patient's medication.
  /// The patient's app applies the change on next load.
  Future<void> updatePatientMedicationStatus(
      String medicationId, String status) async {
    await _db.from('patient_medications').update({
      'status': status,
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', medicationId);
  }

  // ── Panic ─────────────────────────────────────────────────────

  /// Sends an emergency alert to every actively connected doctor,
  /// including the patient's emergency contact details.
  Future<int> sendPanicAlert(UserProfile? profile) async {
    final connections = await getPatientConnections();
    final activeDoctors =
        connections.where((c) => c.status == 'active').toList();
    if (activeDoctors.isEmpty) {
      throw Exception('No connected doctor to alert.');
    }

    final contact = profile?.emergencyContact;
    final phone = profile?.emergencyContactPhone;
    final contactInfo = contact != null
        ? ' Emergency contact: $contact${phone != null ? " ($phone)" : ""}.'
        : phone != null
            ? ' Emergency contact phone: $phone.'
            : '';

    for (final conn in activeDoctors) {
      await notifyDoctor(
        doctorId: conn.doctorId,
        type: 'panic',
        message: 'EMERGENCY: patient needs urgent help.$contactInfo',
      );
    }
    return activeDoctors.length;
  }

  // ── Refill requests ───────────────────────────────────────────

  /// True if this medication already has an unresolved refill request.
  Future<bool> hasPendingRefill(String medicationId) async {
    final rows = await _db
        .from('refill_requests')
        .select('id')
        .eq('medication_id', medicationId)
        .eq('status', 'pending')
        .limit(1);
    return (rows as List).isNotEmpty;
  }

  /// Patient requests a refill; one request per actively connected doctor.
  Future<void> requestRefill(Medication medication) async {
    final patientId = _db.auth.currentUser!.id;
    final connections = await getPatientConnections();
    final activeDoctors =
        connections.where((c) => c.status == 'active').toList();
    if (activeDoctors.isEmpty) {
      throw Exception(
          'No connected doctor to send the refill request to. Connect a doctor first.');
    }
    await _db.from('refill_requests').insert(activeDoctors
        .map((c) => {
              'patient_id': patientId,
              'doctor_id': c.doctorId,
              'medication_id': medication.id,
              'medication_name': medication.name,
            })
        .toList());
  }

  /// Doctor fetches their pending refill requests (with patient names).
  Future<List<RefillRequest>> getDoctorRefillRequests() async {
    final userId = _db.auth.currentUser!.id;
    final rows = await _db
        .from('refill_requests')
        .select('*, patient:user_profiles!patient_id(name)')
        .eq('doctor_id', userId)
        .eq('status', 'pending')
        .order('created_at');
    return (rows as List).map((r) => RefillRequest.fromJson(r)).toList();
  }

  /// Doctor approves or denies a refill request.
  Future<void> resolveRefillRequest(String requestId, String status) async {
    await _db.from('refill_requests').update({
      'status': status,
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', requestId);
  }

  /// Patient fetches resolved requests they have not acknowledged yet.
  Future<List<RefillRequest>> getMyRefillResolutions() async {
    final userId = _db.auth.currentUser!.id;
    final rows = await _db
        .from('refill_requests')
        .select('*, doctor:user_profiles!doctor_id(name)')
        .eq('patient_id', userId)
        .neq('status', 'pending')
        .eq('acknowledged', false)
        .order('updated_at', ascending: false);
    return (rows as List).map((r) => RefillRequest.fromJson(r)).toList();
  }

  Future<void> acknowledgeRefill(String requestId) async {
    await _db
        .from('refill_requests')
        .update({'acknowledged': true}).eq('id', requestId);
  }

  // ── Notifications ─────────────────────────────────────────────

  /// Patient fires a notification to their doctor.
  Future<void> notifyDoctor({
    required String doctorId,
    required String type,
    required String message,
    String? medicationId,
  }) async {
    final patientId = _db.auth.currentUser!.id;
    await _db.from('doctor_notifications').insert({
      'doctor_id': doctorId,
      'patient_id': patientId,
      'type': type,
      'medication_id': medicationId,
      'message': message,
    });
  }

  /// Doctor fetches their unread notifications.
  Future<List<DoctorNotification>> getDoctorNotifications() async {
    final userId = _db.auth.currentUser!.id;
    final rows = await _db
        .from('doctor_notifications')
        .select('*, patient:user_profiles!patient_id(name)')
        .eq('doctor_id', userId)
        .order('created_at', ascending: false)
        .limit(50);
    return (rows as List).map((r) => DoctorNotification.fromJson(r)).toList();
  }

  Future<void> markNotificationRead(String notificationId) async {
    await _db
        .from('doctor_notifications')
        .update({'read': true})
        .eq('id', notificationId);
  }

  /// Called whenever a patient's remaining_pills changes.
  /// Sends a low-stock alert to all active doctors if pills <= threshold.
  Future<void> checkAndNotifyLowStock(Medication medication) async {
    final remaining = medication.remainingPills;
    final total = medication.totalPills;
    if (remaining == null || total == null || total == 0) return;

    const threshold = 7; // notify when 7 or fewer pills remain
    if (remaining > threshold) return;

    final connections = await getPatientConnections();
    final activeDoctors = connections.where((c) => c.status == 'active');
    for (final conn in activeDoctors) {
      await notifyDoctor(
        doctorId: conn.doctorId,
        type: 'low_stock',
        medicationId: medication.id,
        message:
            '${medication.name}: $remaining pill${remaining == 1 ? '' : 's'} remaining.',
      );
    }
  }

  /// Called after N consecutive missed doses for a medication.
  Future<void> notifyMissedDoses(Medication medication, int missedCount) async {
    final connections = await getPatientConnections();
    final activeDoctors = connections.where((c) => c.status == 'active');
    for (final conn in activeDoctors) {
      await notifyDoctor(
        doctorId: conn.doctorId,
        type: 'missed_doses',
        medicationId: medication.id,
        message:
            '${medication.name}: $missedCount missed dose${missedCount == 1 ? '' : 's'} in a row.',
      );
    }
  }
}
