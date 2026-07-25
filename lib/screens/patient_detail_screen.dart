import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/error_helper.dart';
import '../models/doctor_patient_connection.dart';
import '../models/medication.dart';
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
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      final meds =
          await _service.getPatientMedications(widget.connection.patientId);
      if (mounted) setState(() { _medications = meds; _isLoading = false; });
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
    await _service.updateConnectionStatus(widget.connection.id, 'removed');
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

  Widget _buildMedCard(Medication med) {
    final isLow = med.remainingPills != null && med.remainingPills! <= 7;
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
                  Text('${med.dosage}, ${med.type}',
                      style: Theme.of(context).textTheme.bodySmall),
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
          ],
        ),
      ),
    );
  }
}
