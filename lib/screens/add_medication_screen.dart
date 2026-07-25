import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import '../core/theme/app_theme.dart';
import '../core/utils/error_helper.dart';
import '../models/medication.dart';
import '../services/auth_service.dart';
import '../services/database_service.dart';
import '../services/doctor_patient_service.dart';
import '../services/notification_service.dart';

class AddMedicationScreen extends StatefulWidget {
  final Medication? medication;

  const AddMedicationScreen({super.key, this.medication});

  @override
  State<AddMedicationScreen> createState() => _AddMedicationScreenState();
}

class _AddMedicationScreenState extends State<AddMedicationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _dosageController = TextEditingController();
  final _totalPillsController = TextEditingController();
  final _remainingPillsController = TextEditingController();
  final _notesController = TextEditingController();
  final _authService = AuthService();
  final _dbService = DatabaseService.instance;
  final _notificationService = NotificationService.instance;

  String _selectedType = 'Tablet';
  String _selectedSchedule = 'Daily';
  List<TimeOfDay> _reminderTimes = [];
  DateTime _startDate = DateTime.now();
  DateTime? _endDate;
  String? _prescriptionImagePath;
  bool _isLoading = false;

  final List<String> _medicationTypes = [
    'Tablet', 'Capsule', 'Liquid', 'Injection',
    'Drops', 'Inhaler', 'Cream', 'Other',
  ];

  final List<String> _schedules = [
    'Daily', 'Every other day', 'Weekly', 'Custom',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.medication != null) _loadMedicationData();
  }

  void _loadMedicationData() {
    final med = widget.medication!;
    _nameController.text = med.name;
    _dosageController.text = med.dosage;
    _selectedType = med.type;
    _selectedSchedule = med.schedule;
    _startDate = med.startDate;
    _endDate = med.endDate;
    _totalPillsController.text = med.totalPills?.toString() ?? '';
    _remainingPillsController.text = med.remainingPills?.toString() ?? '';
    _notesController.text = med.notes ?? '';
    _prescriptionImagePath = med.prescriptionImagePath;
    _reminderTimes = med.reminderTimes.map((time) {
      final parts = time.split(':');
      return TimeOfDay(
          hour: int.parse(parts[0]), minute: int.parse(parts[1]));
    }).toList();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _dosageController.dispose();
    _totalPillsController.dispose();
    _remainingPillsController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);
    if (pickedFile != null) {
      setState(() => _prescriptionImagePath = pickedFile.path);
    }
  }

  Future<void> _addReminderTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (time != null) {
      setState(() => _reminderTimes.add(time));
    }
  }

  void _removeReminderTime(int index) {
    setState(() => _reminderTimes.removeAt(index));
  }

  Future<void> _selectDate(bool isStartDate) async {
    final picked = await showDatePicker(
      context: context,
      initialDate:
          isStartDate ? _startDate : (_endDate ?? DateTime.now()),
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 3650)),
    );
    if (picked != null) {
      setState(() {
        if (isStartDate) {
          _startDate = picked;
        } else {
          _endDate = picked;
        }
      });
    }
  }

  Future<void> _saveMedication() async {
    if (!_formKey.currentState!.validate()) return;

    if (_reminderTimes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please add at least one reminder time'),
          backgroundColor: AppTheme.accentCoral,
        ),
      );
      return;
    }

    if (_endDate != null && _endDate!.isBefore(_startDate)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('End date cannot be before the start date'),
          backgroundColor: AppTheme.accentCoral,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final userId = _authService.currentUserId!;
      final now = DateTime.now();

      final reminderTimesString = _reminderTimes.map((time) {
        return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
      }).toList();

      final totalPills = _totalPillsController.text.isNotEmpty
          ? int.tryParse(_totalPillsController.text)
          : null;

      final medication = Medication(
        id: widget.medication?.id ?? '${userId}_${now.millisecondsSinceEpoch}',
        userId: userId,
        name: _nameController.text.trim(),
        dosage: _dosageController.text.trim(),
        type: _selectedType,
        schedule: _selectedSchedule,
        reminderTimes: reminderTimesString,
        startDate: _startDate,
        endDate: _endDate,
        totalPills: totalPills,
        // On edit the patient can correct the remaining count, which is how
        // a refill is recorded; falls back to the previous value.
        remainingPills: _remainingPillsController.text.isNotEmpty
            ? int.tryParse(_remainingPillsController.text)
            : (widget.medication?.remainingPills ?? totalPills),
        prescriptionImagePath: _prescriptionImagePath,
        notes: _notesController.text.isNotEmpty
            ? _notesController.text.trim()
            : null,
        // Preserve a paused or completed state instead of silently
        // reactivating, and keep the prescribing doctor on record.
        status: widget.medication?.status ?? 'active',
        prescribedBy: widget.medication?.prescribedBy,
        createdAt: widget.medication?.createdAt ?? now,
        updatedAt: now,
      );

      await _dbService.saveMedication(medication);
      if (medication.status == 'active') {
        await _notificationService.scheduleMedicationReminders(medication);
      } else {
        await _notificationService.cancelMedicationReminders(medication.id);
      }
      // Push straight away so a connected doctor sees the change without
      // waiting for the next home-screen load.
      DoctorPatientService.instance
          .syncMedications([medication]).catchError((_) {});

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(widget.medication != null
                ? 'Medication updated'
                : 'Medication added'),
            backgroundColor: AppTheme.successGreen,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(ErrorHelper.friendly(e)),
            backgroundColor: AppTheme.accentCoral,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.medication != null
            ? 'Edit Medication'
            : 'Add Medication'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16.0),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Basic Information',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                        labelText: 'Medication Name',
                        prefixIcon: Icon(Icons.medication),
                      ),
                      validator: (value) => value == null || value.isEmpty
                          ? 'Please enter medication name'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _dosageController,
                      decoration: const InputDecoration(
                        labelText: 'Dosage',
                        hintText: 'e.g. 500mg, 2 tablets',
                        prefixIcon: Icon(Icons.label),
                      ),
                      validator: (value) => value == null || value.isEmpty
                          ? 'Please enter dosage'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: _selectedType,
                      decoration: const InputDecoration(
                        labelText: 'Type',
                        prefixIcon: Icon(Icons.category),
                      ),
                      items: _medicationTypes
                          .map((type) => DropdownMenuItem(
                              value: type, child: Text(type)))
                          .toList(),
                      onChanged: (value) =>
                          setState(() => _selectedType = value!),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _totalPillsController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Total Pills/Doses (Optional)',
                        prefixIcon: Icon(Icons.inventory),
                      ),
                    ),
                    // Only when editing: lets the patient record a refill.
                    if (widget.medication != null) ...[
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _remainingPillsController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Remaining Pills/Doses',
                          prefixIcon: Icon(Icons.medication_liquid),
                          helperText: 'Update this after a refill',
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Schedule',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: _selectedSchedule,
                      decoration: const InputDecoration(
                        labelText: 'Frequency',
                        prefixIcon: Icon(Icons.calendar_today),
                      ),
                      items: _schedules
                          .map((s) => DropdownMenuItem(
                              value: s, child: Text(s)))
                          .toList(),
                      onChanged: (value) =>
                          setState(() => _selectedSchedule = value!),
                    ),
                    const SizedBox(height: 16),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Start Date'),
                      subtitle: Text(
                          '${_startDate.day}/${_startDate.month}/${_startDate.year}'),
                      trailing: const Icon(Icons.calendar_today),
                      onTap: () => _selectDate(true),
                    ),
                    const Divider(),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('End Date (Optional)'),
                      subtitle: Text(_endDate != null
                          ? '${_endDate!.day}/${_endDate!.month}/${_endDate!.year}'
                          : 'No end date'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_endDate != null)
                            IconButton(
                              icon: const Icon(Icons.clear, size: 18),
                              onPressed: () =>
                                  setState(() => _endDate = null),
                            ),
                          const Icon(Icons.calendar_today),
                        ],
                      ),
                      onTap: () => _selectDate(false),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Reminder Times',
                            style:
                                Theme.of(context).textTheme.titleMedium),
                        TextButton.icon(
                          icon: const Icon(Icons.add_alarm, size: 18),
                          label: const Text('Add Time'),
                          onPressed: _addReminderTime,
                        ),
                      ],
                    ),
                    if (_reminderTimes.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12.0),
                        child: Center(
                            child:
                                Text('No reminder times added yet')),
                      )
                    else
                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _reminderTimes.length,
                        itemBuilder: (context, index) {
                          final time = _reminderTimes[index];
                          return ListTile(
                            dense: true,
                            leading: const Icon(Icons.access_time),
                            title: Text(
                                '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}'),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete_outline,
                                  size: 20),
                              onPressed: () =>
                                  _removeReminderTime(index),
                              color: AppTheme.accentCoral,
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Additional Information',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _notesController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Notes (Optional)',
                        hintText: 'Any instructions or notes',
                        prefixIcon: Icon(Icons.note),
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (_prescriptionImagePath != null)
                      Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.file(
                              File(_prescriptionImagePath!),
                              height: 200,
                              width: double.infinity,
                              fit: BoxFit.cover,
                            ),
                          ),
                          Positioned(
                            top: 8,
                            right: 8,
                            child: IconButton(
                              icon: const Icon(Icons.close),
                              onPressed: () => setState(
                                  () => _prescriptionImagePath = null),
                              style: IconButton.styleFrom(
                                  backgroundColor: Colors.white),
                            ),
                          ),
                        ],
                      )
                    else
                      OutlinedButton.icon(
                        onPressed: _pickImage,
                        icon: const Icon(Icons.add_photo_alternate),
                        label: const Text('Add Prescription Image'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(double.infinity, 50),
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
                onPressed: _isLoading ? null : _saveMedication,
                child: _isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                                Colors.white)),
                      )
                    : Text(widget.medication != null
                        ? 'Update Medication'
                        : 'Add Medication'),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
