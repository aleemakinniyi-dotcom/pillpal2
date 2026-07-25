import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/error_helper.dart';
import '../models/doctor_patient_connection.dart';
import '../models/medication.dart';
import '../models/medication_log.dart';
import '../models/user_profile.dart';
import '../services/doctor_patient_service.dart';
import 'prescribe_medication_screen.dart';

class PatientDetailScreen extends StatefulWidget {
  final DoctorPatientConnection connection;

  const PatientDetailScreen({super.key, required this.connection});

  @override
  State<PatientDetailScreen> createState() => _PatientDetailScreenState();
}

class _PatientDetailScreenState extends State<PatientDetailScreen> {
  final _service = DoctorPatientService.instance;

  List<Medication> _medications = [];
  List<MedicationLog> _logs = [];
  UserProfile? _patientProfile;
  late final TextEditingController _notesController;
  bool _isSavingNotes = false;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _notesController =
        TextEditingController(text: widget.connection.doctorNotes ?? '');
    _load();
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        _service.getPatientMedications(widget.connection.patientId),
        _service.getPatientLogs(widget.connection.patientId),
        _service.getPatientProfile(widget.connection.patientId),
      ]);
      if (mounted) {
        setState(() {
          _medications = results[0] as List<Medication>;
          _logs = results[1] as List<MedicationLog>;
          _patientProfile = results[2] as UserProfile?;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(ErrorHelper.friendly(e)),
          backgroundColor: AppTheme.accentCoral,
        ));
      }
    }
  }

  Future<void> _removePatient() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Remove Patient?'),
        content: Text(
          'You will no longer have access to '
          '${widget.connection.patientName ?? "this patient"}\'s data.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppTheme.accentCoral),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    // 'removed_by_doctor' (not 'removed') so the patient is informed
    // instead of the doctor silently vanishing from their list.
    await _service.updateConnectionStatus(
        widget.connection.id, 'removed_by_doctor');
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.connection.patientName ?? 'Patient'),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) { if (v == 'remove') _removePatient(); },
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: 'remove',
                child: Text('Remove patient',
                    style: TextStyle(color: AppTheme.accentCoral)),
              ),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context)
            .push(MaterialPageRoute(
              builder: (_) => PreScribeMedicationScreen(
                  connection: widget.connection),
            ))
            .then((_) => _load()),
        icon: const Icon(Icons.add),
        label: const Text('Prescribe'),
        backgroundColor: AppTheme.primaryBlue,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _buildHeader(),
                  const SizedBox(height: 16),
                  _buildStatsRow(),
                  const SizedBox(height: 16),
                  _buildMedicalInfoCard(),
                  const SizedBox(height: 16),
                  _buildNotesCard(),
                  const SizedBox(height: 24),
                  Text('Active Medications',
                      style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 12),
                  if (_medications.isEmpty)
                    Card(
                      elevation: 1,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Center(
                          child: Text(
                            'No active medications on record.',
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(color: AppTheme.subtleGrey),
                          ),
                        ),
                      ),
                    )
                  else
                    ..._medications.map((m) => _buildMedCard(m)),
                  const SizedBox(height: 24),
                  Text('Recent Activity',
                      style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 12),
                  _buildRecentActivity(),
                  const SizedBox(height: 80),
                ],
              ),
            ),
    );
  }

  Widget _buildHeader() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            CircleAvatar(
              radius: 32,
              backgroundColor: AppTheme.primaryBlue.withValues(alpha: 0.12),
              child: Text(
                (widget.connection.patientName ?? '?')[0].toUpperCase(),
                style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primaryBlue,
                    fontSize: 24),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.connection.patientName ?? 'Unknown',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    widget.connection.patientEmail ?? '',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${_medications.length} medication${_medications.length == 1 ? '' : 's'} active',
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: AppTheme.primaryBlue),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMedicalInfoCard() {
    final p = _patientProfile;
    final rows = <MapEntry<String, String>>[
      if (p?.age != null) MapEntry('Age', '${p!.age}'),
      if (p?.medicalConditions != null)
        MapEntry('Conditions', p!.medicalConditions!),
      if (p?.allergies != null) MapEntry('Allergies', p!.allergies!),
      if (p?.emergencyContact != null)
        MapEntry(
            'Emergency contact',
            '${p!.emergencyContact!}'
            '${p.emergencyContactPhone != null ? " (${p.emergencyContactPhone})" : ""}'),
      if (p?.emergencyContact == null && p?.emergencyContactPhone != null)
        MapEntry('Emergency phone', p!.emergencyContactPhone!),
    ];

    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: const [
                Icon(Icons.health_and_safety_outlined,
                    size: 18, color: AppTheme.primaryBlue),
                SizedBox(width: 8),
                Text('Medical Information',
                    style: TextStyle(fontWeight: FontWeight.w600)),
              ],
            ),
            const SizedBox(height: 12),
            if (rows.isEmpty)
              Text(
                'The patient has not filled in their medical details.',
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: AppTheme.subtleGrey),
              )
            else
              ...rows.map((e) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 130,
                          child: Text(e.key,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: AppTheme.subtleGrey)),
                        ),
                        Expanded(
                          child: Text(e.value,
                              style: Theme.of(context).textTheme.bodyMedium),
                        ),
                      ],
                    ),
                  )),
          ],
        ),
      ),
    );
  }

  Widget _buildNotesCard() {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: const [
                Icon(Icons.edit_note_outlined,
                    size: 20, color: AppTheme.primaryBlue),
                SizedBox(width: 8),
                Text('My Notes', style: TextStyle(fontWeight: FontWeight.w600)),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notesController,
              maxLines: 4,
              minLines: 2,
              decoration: const InputDecoration(
                hintText:
                    'Private clinical notes about this patient, e.g. dosage '
                    'changes, review dates...',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _isSavingNotes
                    ? null
                    : () async {
                        setState(() => _isSavingNotes = true);
                        try {
                          await _service.saveDoctorNotes(
                              widget.connection.id,
                              _notesController.text.trim());
                          if (mounted) {
                            ScaffoldMessenger.of(context)
                                .showSnackBar(const SnackBar(
                              content: Text('Notes saved.'),
                              backgroundColor: AppTheme.successGreen,
                              duration: Duration(seconds: 2),
                            ));
                          }
                        } catch (e) {
                          if (mounted) {
                            ScaffoldMessenger.of(context)
                                .showSnackBar(SnackBar(
                              content: Text(ErrorHelper.friendly(e)),
                              backgroundColor: AppTheme.accentCoral,
                            ));
                          }
                        } finally {
                          if (mounted) {
                            setState(() => _isSavingNotes = false);
                          }
                        }
                      },
                icon: _isSavingNotes
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.save_outlined, size: 18),
                label: const Text('Save Notes'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Stats (mirrors the patient's own home screen calculations) ──

  double get _adherenceRate {
    if (_logs.isEmpty) return 0.0;
    final taken = _logs.where((l) => l.status == 'taken').length;
    return (taken / _logs.length) * 100;
  }

  int get _streak {
    final takenDays = <String>{};
    for (final log in _logs) {
      if (log.status == 'taken') {
        final d = log.scheduledTime;
        takenDays.add('${d.year}-${d.month}-${d.day}');
      }
    }
    final now = DateTime.now();
    int streak = 0;
    final todayKey = '${now.year}-${now.month}-${now.day}';
    if (takenDays.contains(todayKey)) streak = 1;
    for (int i = 1; i < 30; i++) {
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

  Widget _buildStatsRow() {
    final missed = _logs.where((l) => l.status == 'skipped').length;
    return Row(
      children: [
        Expanded(
          child: _buildStatCard(
            'Adherence (30d)',
            _logs.isEmpty ? 'No data' : '${_adherenceRate.toStringAsFixed(0)}%',
            Icons.trending_up,
            AppTheme.successGreen,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildStatCard(
            'Streak',
            _logs.isEmpty ? 'No data' : '$_streak day${_streak == 1 ? '' : 's'}',
            Icons.local_fire_department,
            AppTheme.accentCoral,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildStatCard(
            'Missed (30d)',
            _logs.isEmpty ? 'No data' : '$missed',
            Icons.event_busy,
            AppTheme.warningAmber,
          ),
        ),
      ],
    );
  }

  Widget _buildStatCard(
      String title, String value, IconData icon, Color color) {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        child: Column(
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 6),
            Text(
              value,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(color: color, fontWeight: FontWeight.bold),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              title,
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecentActivity() {
    if (_logs.isEmpty) {
      return Card(
        elevation: 1,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: Text(
              'No activity recorded yet. Stats appear after the patient '
              'logs doses in their app.',
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: AppTheme.subtleGrey),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    final recent = _logs.take(7).toList();
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Column(
        children: [
          for (int i = 0; i < recent.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            ListTile(
              dense: true,
              leading: Icon(
                recent[i].status == 'taken'
                    ? Icons.check_circle_outline
                    : Icons.cancel_outlined,
                color: recent[i].status == 'taken'
                    ? AppTheme.successGreen
                    : AppTheme.accentCoral,
                size: 22,
              ),
              title: Text(recent[i].medicationName),
              subtitle: Text(
                DateFormat('EEE, MMM d · h:mm a')
                    .format(recent[i].scheduledTime),
              ),
              trailing: Text(
                recent[i].status == 'taken' ? 'Taken' : 'Skipped',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: recent[i].status == 'taken'
                      ? AppTheme.successGreen
                      : AppTheme.accentCoral,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _changeMedicationStatus(Medication med, String status) async {
    final actionLabel = status == 'paused'
        ? 'pause'
        : status == 'active'
            ? 'resume'
            : 'stop';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('${actionLabel[0].toUpperCase()}${actionLabel.substring(1)} ${med.name}?'),
        content: Text(
            'The change will apply in the patient\'s app the next time they open it.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: status == 'completed'
                ? TextButton.styleFrom(foregroundColor: AppTheme.accentCoral)
                : null,
            child: Text(actionLabel[0].toUpperCase() + actionLabel.substring(1)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _service.updatePatientMedicationStatus(med.id, status);
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(ErrorHelper.friendly(e)),
          backgroundColor: AppTheme.accentCoral,
        ));
      }
    }
  }

  Widget _buildMedCard(Medication med) {
    final isLow = med.remainingPills != null && med.remainingPills! <= 7;
    final isPaused = med.status == 'paused';
    return Card(
      elevation: 1,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppTheme.primaryBlue.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.medication,
                  color: AppTheme.primaryBlue, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(med.name,
                      style: Theme.of(context).textTheme.titleSmall),
                  Text(
                      '${med.dosage}, ${med.type}'
                      '${isPaused ? " (paused)" : ""}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: isPaused ? AppTheme.warningAmber : null)),
                  if (med.prescribedBy != null)
                    Text('Prescribed by you',
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: AppTheme.secondaryMint)),
                ],
              ),
            ),
            if (med.remainingPills != null)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: isLow
                      ? AppTheme.accentCoral.withValues(alpha: 0.15)
                      : AppTheme.successGreen.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${med.remainingPills} left',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: isLow
                        ? AppTheme.accentCoral
                        : AppTheme.successGreen,
                  ),
                ),
              ),
            PopupMenuButton<String>(
              iconSize: 20,
              onSelected: (v) => _changeMedicationStatus(med, v),
              itemBuilder: (_) => [
                if (isPaused)
                  const PopupMenuItem(value: 'active', child: Text('Resume'))
                else
                  const PopupMenuItem(value: 'paused', child: Text('Pause')),
                const PopupMenuItem(
                  value: 'completed',
                  child: Text('Stop',
                      style: TextStyle(color: AppTheme.accentCoral)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
