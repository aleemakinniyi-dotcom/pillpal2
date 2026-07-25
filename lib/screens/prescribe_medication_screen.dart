// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/error_helper.dart';
import '../models/doctor_patient_connection.dart';
import '../models/medication.dart';
import '../services/doctor_patient_service.dart';

class PreScribeMedicationScreen extends StatefulWidget {
  final DoctorPatientConnection connection;

  const PreScribeMedicationScreen({super.key, required this.connection});

  @override
  State<PreScribeMedicationScreen> createState() =>
      _PreScribeMedicationScreenState();
}

class _PreScribeMedicationScreenState
    extends State<PreScribeMedicationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _service = DoctorPatientService.instance;
  bool _isLoading = false;

  final _nameController = TextEditingController();
  final _dosageController = TextEditingController();
  final _notesController = TextEditingController();
  int? _totalPills;
  String _type = 'Tablet';
  String _schedule = 'Daily';

  static const _types = [
    'Tablet', 'Capsule', 'Liquid', 'Injection', 'Drops', 'Inhaler', 'Cream', 'Other'
  ];
  static const _schedules = ['Daily', 'Every other day', 'Weekly', 'Custom'];

  @override
  void dispose() {
    _nameController.dispose();
    _dosageController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _prescribe() async {
    if (!_formKey.currentState!.validate()) return;
    _formKey.currentState!.save();
    setState(() => _isLoading = true);
    try {
      final now = DateTime.now();
      final med = Medication(
        id: const Uuid().v4(),
        userId: widget.connection.patientId,
        name: _nameController.text.trim(),
        dosage: _dosageController.text.trim(),
        type: _type,
        schedule: _schedule,
        reminderTimes: const [],
        startDate: now,
        totalPills: _totalPills,
        remainingPills: _totalPills,
        notes: _notesController.text.trim().isEmpty
            ? null
            : _notesController.text.trim(),
        status: 'active',
        createdAt: now,
        updatedAt: now,
      );
      await _service.prescribeMedication(med);
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Prescription sent.'),
          backgroundColor: AppTheme.successGreen,
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(ErrorHelper.friendly(e)),
          backgroundColor: AppTheme.accentCoral,
        ));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Prescribe to ${widget.connection.patientName ?? "Patient"}'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                elevation: 2,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Medication Details',
                          style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _nameController,
                        decoration: const InputDecoration(
                          labelText: 'Medication Name',
                          prefixIcon: Icon(Icons.medication_outlined),
                        ),
                        validator: (v) =>
                            v == null || v.trim().isEmpty ? 'Required' : null,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _dosageController,
                        decoration: const InputDecoration(
                          labelText: 'Dosage (e.g. 500mg)',
                          prefixIcon: Icon(Icons.scale_outlined),
                        ),
                        validator: (v) =>
                            v == null || v.trim().isEmpty ? 'Required' : null,
                      ),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                        value: _type,
                        decoration: const InputDecoration(
                          labelText: 'Type',
                          prefixIcon: Icon(Icons.category_outlined),
                        ),
                        items: _types
                            .map((t) =>
                                DropdownMenuItem(value: t, child: Text(t)))
                            .toList(),
                        onChanged: (v) => setState(() => _type = v!),
                      ),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                        value: _schedule,
                        decoration: const InputDecoration(
                          labelText: 'Schedule',
                          prefixIcon: Icon(Icons.schedule_outlined),
                        ),
                        items: _schedules
                            .map((s) =>
                                DropdownMenuItem(value: s, child: Text(s)))
                            .toList(),
                        onChanged: (v) => setState(() => _schedule = v!),
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Total Pills (optional)',
                          prefixIcon: Icon(Icons.numbers_outlined),
                        ),
                        onSaved: (v) =>
                            _totalPills = v != null && v.isNotEmpty
                                ? int.tryParse(v)
                                : null,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _notesController,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Notes (optional)',
                          prefixIcon: Icon(Icons.notes_outlined),
                          hintText: 'Instructions, warnings, etc.',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                height: 50,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _prescribe,
                  child: _isLoading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                  Colors.white)),
                        )
                      : const Text('Send Prescription'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
