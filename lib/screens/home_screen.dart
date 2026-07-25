import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/error_helper.dart';
import '../models/doctor_appointment.dart';
import '../models/medication.dart';
import '../models/medication_log.dart';
import '../services/auth_service.dart';
import '../services/database_service.dart';
import '../services/doctor_patient_service.dart';
import '../services/notification_service.dart';
import 'add_medication_screen.dart';
import 'medications_list_screen.dart';
import 'adherence_tracking_screen.dart';
import 'appointments_screen.dart';
import 'settings_screen.dart';
import 'connect_doctor_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  final _authService = AuthService();
  final _dbService = DatabaseService.instance;
  final _dpService = DoctorPatientService.instance;

  List<Medication> _todaysMedications = [];
  List<MedicationLog> _todaysLogs = [];
  List<DoctorAppointment> _upcomingAppointments = [];
  bool _isLoading = true;
  int _currentStreak = 0;
  double _adherenceRate = 0.0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadData();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _loadData();
  }

  Future<void> _loadData({bool showSpinner = true}) async {
    if (showSpinner) setState(() => _isLoading = true);
    try {
      final userId = _authService.currentUserId!;

      // Pull down any medications a doctor prescribed since last load.
      // Best-effort: offline patients still see all their local data.
      await _pullPrescribedMedications(userId);

      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final tomorrow = today.add(const Duration(days: 1));

      // Run all DB fetches in parallel for speed
      final results = await Future.wait([
        _dbService.getActiveMedications(userId),
        _dbService.getMedicationLogs(userId, startDate: today, endDate: tomorrow),
        _dbService.getDoctorAppointments(userId),
        _dbService.getMedicationLogs(
          userId,
          startDate: now.subtract(const Duration(days: 365)),
          endDate: now,
        ),
        _dbService.getMedicationLogs(
          userId,
          startDate: now.subtract(const Duration(days: 30)),
          endDate: now,
        ),
      ]);

      final medications = results[0] as List<Medication>;
      final todaysLogs = results[1] as List<MedicationLog>;
      final allAppointments = results[2] as List<DoctorAppointment>;
      final yearLogs = results[3] as List<MedicationLog>;
      final monthLogs = results[4] as List<MedicationLog>;

      final upcoming = allAppointments
          .where((a) => a.appointmentDate.isAfter(now))
          .toList()
        ..sort((a, b) => a.appointmentDate.compareTo(b.appointmentDate));

      final streak = _computeStreak(yearLogs);
      final adherence = _computeAdherence(monthLogs);

      if (mounted) {
        setState(() {
          _todaysMedications = medications;
          _todaysLogs = todaysLogs;
          _upcomingAppointments = upcoming.take(3).toList();
          _currentStreak = streak;
          _adherenceRate = adherence;
          _isLoading = false;
        });
      }

      // Rebuild this user's reminders if the device last scheduled for
      // somebody else (or nobody, e.g. after a fresh sign-in).
      _ensureRemindersForCurrentUser(userId, medications, allAppointments)
          .catchError((_) {});

      // Best-effort background checks; failures never block the home screen
      _checkMissedDoses(medications, monthLogs).catchError((_) {});
      _checkRefillResolutions().catchError((_) {});

      // Push local state up on every load. The app lifecycle observer
      // reloads on resume, so anything logged offline syncs as soon as
      // the app is opened with a connection again.
      // Sync every medication, not just active ones, so paused and
      // completed states reach the doctor's view too.
      _dbService
          .getMedications(userId)
          .then((all) => _dpService.syncMedications(all))
          .catchError((_) {});
      _syncLogsToCloud(userId);
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(ErrorHelper.friendly(e)),
            backgroundColor: AppTheme.accentCoral,
          ),
        );
      }
    }
  }

  int _computeStreak(List<MedicationLog> logs) {
    final takenDays = <String>{};
    for (final log in logs) {
      if (log.status == 'taken') {
        final d = log.scheduledTime;
        takenDays.add('${d.year}-${d.month}-${d.day}');
      }
    }
    final now = DateTime.now();
    // Start from yesterday (i=1) so an incomplete today does not break the streak.
    // Today is counted as a bonus if anything was already taken today.
    int streak = 0;
    final todayKey = '${now.year}-${now.month}-${now.day}';
    if (takenDays.contains(todayKey)) streak = 1;
    for (int i = 1; i < 365; i++) {
      final date = now.subtract(Duration(days: i));
      final key = '${date.year}-${date.month}-${date.day}';
      if (takenDays.contains(key)) {
        streak++;
      } else {
        break;
      }
    }
    return streak;
  }

  double _computeAdherence(List<MedicationLog> logs) {
    if (logs.isEmpty) return 0.0;
    final taken = logs.where((l) => l.status == 'taken').length;
    return (taken / logs.length) * 100;
  }

  /// Imports doctor-prescribed medications and applies doctor-made status
  /// changes (pause/resume/stop). Only medications with prescribed_by set
  /// are ever imported, so a patient's own (possibly deleted) entries are
  /// never resurrected; status changes apply to any medication the doctor
  /// can see.
  Future<void> _pullPrescribedMedications(String userId) async {
    try {
      final remote = await _dpService.getMyRemoteMedications();
      final local = await _dbService.getMedications(userId);
      final localById = {for (final m in local) m.id: m};

      int imported = 0;
      int statusChanges = 0;
      for (final med in remote) {
        final localMed = localById[med.id];
        if (localMed == null) {
          // New doctor prescription (never import completed ones)
          if (med.prescribedBy != null && med.status != 'completed') {
            await _dbService.saveMedication(med);
            if (med.status == 'active' && med.reminderTimes.isNotEmpty) {
              await NotificationService.instance
                  .scheduleMedicationReminders(med);
            }
            imported++;
          }
        } else if (localMed.status != med.status &&
            med.updatedAt.isAfter(localMed.updatedAt)) {
          // Doctor changed the status more recently than any local edit
          final updated = localMed.copyWith(
              status: med.status, updatedAt: med.updatedAt);
          await _dbService.updateMedication(updated);
          if (med.status == 'active' && updated.reminderTimes.isNotEmpty) {
            await NotificationService.instance
                .scheduleMedicationReminders(updated);
          } else {
            await NotificationService.instance
                .cancelMedicationReminders(updated.id);
          }
          statusChanges++;
        }
      }

      if ((imported > 0 || statusChanges > 0) && mounted) {
        final parts = <String>[
          if (imported > 0)
            imported == 1
                ? 'Your doctor prescribed a new medication. Open it to set reminder times.'
                : 'Your doctor prescribed $imported new medications. Open them to set reminder times.',
          if (statusChanges > 0)
            statusChanges == 1
                ? 'Your doctor updated the status of one of your medications.'
                : 'Your doctor updated the status of $statusChanges of your medications.',
        ];
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(parts.join(' ')),
            backgroundColor: AppTheme.primaryBlue,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } catch (_) {
      // Offline or Supabase unreachable: local data still loads normally.
    }
  }

  /// Notifications are device-wide and outlive a sign-out, so after a user
  /// switch the schedule must be rebuilt for whoever is now signed in.
  /// Keyed by user id, this runs once per account rather than every load.
  Future<void> _ensureRemindersForCurrentUser(
    String userId,
    List<Medication> medications,
    List<DoctorAppointment> appointments,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getString('reminders_owner') == userId) return;

    final notifier = NotificationService.instance;
    await notifier.cancelAllNotifications();

    for (final med in medications) {
      if (med.reminderTimes.isNotEmpty) {
        await notifier.scheduleMedicationReminders(med);
      }
    }
    final now = DateTime.now();
    for (final appt in appointments) {
      if (appt.reminderSet && appt.appointmentDate.isAfter(now)) {
        await notifier.scheduleAppointmentReminder(
            appt.id, appt.doctorName, appt.appointmentDate);
      }
    }
    await prefs.setString('reminders_owner', userId);
  }

  /// Detects medications with 2+ consecutive fully-missed days and alerts
  /// connected doctors, at most once per day per medication.
  Future<void> _checkMissedDoses(
      List<Medication> medications, List<MedicationLog> monthLogs) async {
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();
    final todayKey = '${now.year}-${now.month}-${now.day}';

    for (final med in medications) {
      if (med.reminderTimes.isEmpty) continue;
      // Only consider medications that started at least 2 days ago
      if (now.difference(med.startDate).inDays < 2) continue;

      int consecutiveMissedDays = 0;
      for (int d = 1; d <= 3; d++) {
        final day = now.subtract(Duration(days: d));
        final takenThatDay = monthLogs.any((l) =>
            l.medicationId == med.id &&
            l.status == 'taken' &&
            l.scheduledTime.year == day.year &&
            l.scheduledTime.month == day.month &&
            l.scheduledTime.day == day.day);
        if (takenThatDay) break;
        consecutiveMissedDays++;
      }

      if (consecutiveMissedDays >= 2) {
        final throttleKey = 'missed_notified_${med.id}';
        if (prefs.getString(throttleKey) == todayKey) continue;
        await _dpService.notifyMissedDoses(
            med, consecutiveMissedDays * med.reminderTimes.length);
        await prefs.setString(throttleKey, todayKey);
      }
    }
  }

  /// Surfaces approved/denied refill outcomes to the patient once each.
  Future<void> _checkRefillResolutions() async {
    final resolutions = await _dpService.getMyRefillResolutions();
    if (resolutions.isEmpty || !mounted) return;

    final first = resolutions.first;
    final approved = first.status == 'approved';
    // Every resolution is acknowledged below, so summarise the extras
    // rather than silently swallowing them.
    final others = resolutions.length - 1;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Dr. ${first.doctorName ?? "your doctor"} '
          '${approved ? "approved" : "declined"} your refill request for '
          '${first.medicationName}.'
          '${approved ? " Update your pill count once you have the refill." : ""}'
          '${others > 0 ? " ($others other refill update${others == 1 ? "" : "s"} also resolved.)" : ""}',
        ),
        backgroundColor:
            approved ? AppTheme.successGreen : AppTheme.warningAmber,
        duration: const Duration(seconds: 5),
      ),
    );
    for (final r in resolutions) {
      await _dpService.acknowledgeRefill(r.id);
    }
  }

  Future<void> _sendPanicAlert() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        icon: const Icon(Icons.emergency_outlined,
            color: AppTheme.accentCoral, size: 40),
        title: const Text('Send Emergency Alert?'),
        content: const SizedBox(
          width: double.maxFinite,
          child: Text(
              'All your connected doctors will be alerted immediately, along '
              'with your emergency contact details.\n\n'
              'If this is a life-threatening emergency, also call your local '
              'emergency number.'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.accentCoral),
            child: const Text('SEND ALERT'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      final userId = _authService.currentUserId!;
      final profile = await _dbService.getUserProfile(userId);
      final alerted = await _dpService.sendPanicAlert(profile);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
              'Emergency alert sent to $alerted doctor${alerted == 1 ? '' : 's'}.'),
          backgroundColor: AppTheme.accentCoral,
          duration: const Duration(seconds: 5),
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(e.toString().contains('No connected doctor')
              ? 'No connected doctors to alert. Connect a doctor first, and '
                  'call your local emergency number if you need urgent help.'
              : ErrorHelper.friendly(e)),
          backgroundColor: AppTheme.accentCoral,
          duration: const Duration(seconds: 5),
        ));
      }
    }
  }

  Future<void> _requestRefill(Medication medication) async {
    try {
      if (await _dpService.hasPendingRefill(medication.id)) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('A refill request for this medication is already '
                'waiting for your doctor.'),
            backgroundColor: AppTheme.warningAmber,
          ));
        }
        return;
      }
      await _dpService.requestRefill(medication);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Refill request sent to your doctor.'),
          backgroundColor: AppTheme.successGreen,
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(e.toString().contains('No connected doctor')
              ? 'Connect a doctor first to request refills.'
              : ErrorHelper.friendly(e)),
          backgroundColor: AppTheme.accentCoral,
        ));
      }
    }
  }

  /// Best-effort: push the last 30 days of logs to Supabase so connected
  /// doctors see up-to-date adherence stats. Failures are silent.
  void _syncLogsToCloud(String userId) {
    final now = DateTime.now();
    _dbService
        .getMedicationLogs(userId,
            startDate: now.subtract(const Duration(days: 30)), endDate: now)
        .then((logs) => _dpService.syncMedicationLogs(logs))
        .catchError((_) {});
  }

  Future<void> _markMedicationTaken(Medication medication) async {
    final alreadyTaken = _todaysLogs.any(
      (log) => log.medicationId == medication.id && log.status == 'taken',
    );
    if (alreadyTaken) return;

    try {
      final userId = _authService.currentUserId!;
      final now = DateTime.now();

      final log = MedicationLog(
        id: '${medication.id}_${now.millisecondsSinceEpoch}',
        userId: userId,
        medicationId: medication.id,
        medicationName: medication.name,
        scheduledTime: now,
        takenTime: now,
        status: 'taken',
        createdAt: now,
      );

      // Optimistically update UI first, then persist
      setState(() => _todaysLogs = [..._todaysLogs, log]);

      await _dbService.saveMedicationLog(log);
      _syncLogsToCloud(userId);

      if (medication.remainingPills != null && medication.remainingPills! > 0) {
        final updated = medication.copyWith(
          remainingPills: medication.remainingPills! - 1,
          updatedAt: now,
        );
        await _dbService.updateMedication(updated);

        // Sync to Supabase and check low-stock threshold for connected doctors.
        // Both are best-effort: failures are non-fatal and silently ignored.
        final allMeds = await _dbService.getActiveMedications(userId);
        _dpService.syncMedications(allMeds).catchError((_) {});
        _dpService.checkAndNotifyLowStock(updated).catchError((_) {});

        _loadData(showSpinner: false);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✓ Marked as taken'),
            backgroundColor: AppTheme.successGreen,
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      // Roll back optimistic update
      await _loadData(showSpinner: false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(ErrorHelper.friendly(e)),
            backgroundColor: AppTheme.accentCoral,
          ),
        );
      }
    }
  }

  Future<void> _unmarkMedicationTaken(Medication medication) async {
    // Safe lookup — never throws
    final MedicationLog? log = _todaysLogs.where(
      (l) => l.medicationId == medication.id && l.status == 'taken',
    ).firstOrNull;

    if (log == null) return; // already unmarked or not found

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Undo Dose?'),
        content: SizedBox(
          width: double.maxFinite,
          child:
              Text('Mark "${medication.name}" as not taken yet for today?'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppTheme.accentCoral),
            child: const Text('Undo'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final updatedLog = log.copyWith(status: 'skipped', clearTakenTime: true);

      // Optimistically update UI
      setState(() {
        _todaysLogs = _todaysLogs
            .map((l) => l.id == log.id ? updatedLog : l)
            .toList();
      });

      await _dbService.updateMedicationLog(updatedLog);
      _syncLogsToCloud(_authService.currentUserId!);

      if (medication.remainingPills != null) {
        final updated = medication.copyWith(
          remainingPills: medication.remainingPills! + 1,
          updatedAt: DateTime.now(),
        );
        await _dbService.updateMedication(updated);
        _loadData(showSpinner: false);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('↩ Dose unmarked'),
            backgroundColor: AppTheme.warningAmber,
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      await _loadData(showSpinner: false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(ErrorHelper.friendly(e)),
            backgroundColor: AppTheme.accentCoral,
          ),
        );
      }
    }
  }

  // ── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('PillPal'),
        actions: [
          Tooltip(
            message: 'Emergency: alert your doctors',
            child: IconButton(
              icon: const Icon(Icons.emergency_outlined,
                  color: AppTheme.accentCoral),
              onPressed: _sendPanicAlert,
            ),
          ),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            onPressed: () {
              Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => const SettingsScreen()))
                  .then((_) => _loadData());
            },
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadData,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildGreetingCard(),
                    const SizedBox(height: 16),
                    _buildStatsRow(),
                    const SizedBox(height: 24),
                    _buildQuickActions(),
                    const SizedBox(height: 24),
                    _buildTodaysMedications(),
                    if (_upcomingAppointments.isNotEmpty) ...[
                      const SizedBox(height: 24),
                      _buildUpcomingAppointments(),
                    ],
                    const SizedBox(height: 32),
                  ],
                ),
              ),
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => const AddMedicationScreen()))
              .then((_) => _loadData());
        },
        icon: const Icon(Icons.add),
        label: const Text('Add Medication'),
        backgroundColor: AppTheme.primaryBlue,
      ),
    );
  }

  Widget _buildGreetingCard() {
    final hour = DateTime.now().hour;
    final String greeting;
    if (hour < 12) {
      greeting = 'Good Morning';
    } else if (hour < 17) {
      greeting = 'Good Afternoon';
    } else {
      greeting = 'Good Evening';
    }

    final takenCount = _todaysMedications.where((m) =>
        _todaysLogs.any((l) => l.medicationId == m.id && l.status == 'taken')).length;
    final total = _todaysMedications.length;

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppTheme.primaryBlue.withValues(alpha: 0.85),
              AppTheme.secondaryMint.withValues(alpha: 0.7),
            ],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              greeting,
              style: const TextStyle(
                  fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white),
            ),
            const SizedBox(height: 6),
            Text(
              DateFormat('EEEE, MMMM d, y').format(DateTime.now()),
              style: const TextStyle(fontSize: 14, color: Colors.white70),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Icon(Icons.medication, color: Colors.white, size: 18),
                const SizedBox(width: 8),
                Text(
                  total == 0
                      ? 'No medications today'
                      : '$takenCount / $total medication${total == 1 ? '' : 's'} taken',
                  style: const TextStyle(fontSize: 14, color: Colors.white),
                ),
              ],
            ),
            if (_upcomingAppointments.isNotEmpty) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.calendar_today, color: Colors.white70, size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Next: Dr. ${_upcomingAppointments.first.doctorName}, '
                      '${DateFormat('MMM d').format(_upcomingAppointments.first.appointmentDate)}',
                      style: const TextStyle(fontSize: 13, color: Colors.white70),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStatsRow() {
    return Row(
      children: [
        Expanded(
          child: _buildStatCard(
            'Streak',
            '$_currentStreak ${_currentStreak == 1 ? 'day' : 'days'}',
            Icons.local_fire_department,
            AppTheme.accentCoral,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildStatCard(
            'Adherence',
            '${_adherenceRate.toStringAsFixed(0)}%',
            Icons.trending_up,
            AppTheme.successGreen,
          ),
        ),
      ],
    );
  }

  Widget _buildStatCard(String title, String value, IconData icon, Color color) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 20),
                const SizedBox(width: 8),
                Text(title, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              value,
              style: Theme.of(context)
                  .textTheme
                  .headlineMedium
                  ?.copyWith(color: color, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActions() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Quick Actions', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildActionCard(
                'Medications',
                Icons.medication_outlined,
                AppTheme.primaryBlue,
                () => Navigator.of(context)
                    .push(MaterialPageRoute(
                        builder: (_) => const MedicationsListScreen()))
                    .then((_) => _loadData()),
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: _buildActionCard(
                'Adherence',
                Icons.insights_outlined,
                AppTheme.secondaryMint,
                () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const AdherenceTrackingScreen())),
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: _buildActionCard(
                'Appointments',
                Icons.calendar_today_outlined,
                AppTheme.warningAmber,
                () => Navigator.of(context)
                    .push(MaterialPageRoute(
                        builder: (_) => const AppointmentsScreen()))
                    .then((_) => _loadData()),
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: _buildActionCard(
                'My Doctors',
                Icons.medical_services_outlined,
                AppTheme.secondaryMint,
                () => Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => const ConnectDoctorScreen())),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildActionCard(
      String title, IconData icon, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Card(
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 2),
          child: Column(
            children: [
              Icon(icon, color: color, size: 32),
              const SizedBox(height: 8),
              // Row + Flexible + FittedBox: the label is laid out on a
              // single line and scales down if the card is ever too
              // narrow. It can never break onto a second line.
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        title,
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(fontWeight: FontWeight.w600),
                        maxLines: 1,
                        softWrap: false,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTodaysMedications() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text("Today's Medications",
            style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        if (_todaysMedications.isEmpty)
          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Center(
                child: Column(
                  children: [
                    Icon(Icons.medication_outlined,
                        size: 48, color: AppTheme.subtleGrey),
                    const SizedBox(height: 12),
                    Text(
                      'No medications scheduled',
                      style: Theme.of(context)
                          .textTheme
                          .bodyLarge
                          ?.copyWith(color: AppTheme.subtleGrey),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Tap + Add Medication to get started',
                      style: Theme.of(context).textTheme.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
          )
        else
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _todaysMedications.length,
            itemBuilder: (context, index) =>
                _buildMedicationCard(_todaysMedications[index]),
          ),
      ],
    );
  }

  Widget _buildMedicationCard(Medication medication) {
    final isTaken = _todaysLogs.any(
        (log) => log.medicationId == medication.id && log.status == 'taken');
    final textColor =
        isTaken ? AppTheme.subtleGrey : Theme.of(context).textTheme.titleMedium?.color;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          children: [
            // Status icon
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: isTaken
                    ? AppTheme.successGreen.withValues(alpha: 0.15)
                    : AppTheme.primaryBlue.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                isTaken ? Icons.check_circle : Icons.medication,
                color:
                    isTaken ? AppTheme.successGreen : AppTheme.primaryBlue,
                size: 28,
              ),
            ),
            const SizedBox(width: 16),
            // Details
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    medication.name,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          decoration: isTaken
                              ? TextDecoration.lineThrough
                              : TextDecoration.none,
                          decorationColor: AppTheme.subtleGrey,
                          color: textColor,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${medication.dosage} · ${medication.type}',
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: isTaken ? AppTheme.subtleGrey : null),
                  ),
                  if (medication.reminderTimes.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      medication.reminderTimes.join(', '),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: isTaken
                                ? AppTheme.subtleGrey
                                : AppTheme.primaryBlue,
                          ),
                    ),
                  ],
                ],
              ),
            ),
            // Refill request shortcut for low-stock medications
            if (medication.remainingPills != null &&
                medication.remainingPills! <= 7)
              Tooltip(
                message: 'Request refill from your doctor',
                child: IconButton(
                  icon: const Icon(Icons.local_pharmacy_outlined),
                  color: AppTheme.warningAmber,
                  onPressed: () => _requestRefill(medication),
                ),
              ),
            // Action button
            if (isTaken)
              Tooltip(
                message: 'Undo: mark as not taken',
                child: IconButton(
                  icon: const Icon(Icons.undo_rounded),
                  color: AppTheme.subtleGrey,
                  onPressed: () => _unmarkMedicationTaken(medication),
                ),
              )
            else
              Tooltip(
                message: 'Mark as taken',
                child: IconButton(
                  icon: const Icon(Icons.check_circle_outline_rounded),
                  color: AppTheme.successGreen,
                  onPressed: () => _markMedicationTaken(medication),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildUpcomingAppointments() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Upcoming Appointments',
                style: Theme.of(context).textTheme.titleLarge),
            TextButton(
              onPressed: () => Navigator.of(context)
                  .push(MaterialPageRoute(
                      builder: (_) => const AppointmentsScreen()))
                  .then((_) => _loadData()),
              child: const Text('See all'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _upcomingAppointments.length,
          itemBuilder: (context, index) =>
              _buildAppointmentPreviewCard(_upcomingAppointments[index]),
        ),
      ],
    );
  }

  Widget _buildAppointmentPreviewCard(DoctorAppointment appointment) {
    // Compare date-only to avoid hour-of-day affecting badge logic
    final now = DateTime.now();
    final todayDate = DateTime(now.year, now.month, now.day);
    final apptDate = DateTime(
      appointment.appointmentDate.year,
      appointment.appointmentDate.month,
      appointment.appointmentDate.day,
    );
    final daysUntil = apptDate.difference(todayDate).inDays;

    final String badge;
    final Color badgeColor;
    if (daysUntil == 0) {
      badge = 'TODAY';
      badgeColor = AppTheme.accentCoral;
    } else if (daysUntil == 1) {
      badge = 'TOMORROW';
      badgeColor = AppTheme.warningAmber;
    } else {
      badge = 'In $daysUntil days';
      badgeColor = AppTheme.primaryBlue;
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: () => Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const AppointmentsScreen()))
            .then((_) => _loadData()),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(14.0),
          child: Row(
            children: [
              // Date badge
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: AppTheme.warningAmber.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      DateFormat('MMM').format(appointment.appointmentDate),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppTheme.warningAmber,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    Text(
                      DateFormat('d').format(appointment.appointmentDate),
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            color: AppTheme.warningAmber,
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              // Info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Dr. ${appointment.doctorName}',
                      style: Theme.of(context).textTheme.titleSmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      appointment.specialty,
                      style: Theme.of(context).textTheme.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.access_time,
                            size: 13, color: AppTheme.subtleGrey),
                        const SizedBox(width: 4),
                        Text(
                          DateFormat('h:mm a')
                              .format(appointment.appointmentDate),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(width: 10),
                        const Icon(Icons.location_on,
                            size: 13, color: AppTheme.subtleGrey),
                        const SizedBox(width: 2),
                        Expanded(
                          child: Text(
                            appointment.location,
                            style: Theme.of(context).textTheme.bodySmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // Days badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  badge,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: badgeColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
