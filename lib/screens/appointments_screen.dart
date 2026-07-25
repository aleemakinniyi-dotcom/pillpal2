import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/error_helper.dart';
import '../models/doctor_appointment.dart';
import '../models/doctor_patient_connection.dart';
import '../services/auth_service.dart';
import '../services/database_service.dart';
import '../services/doctor_patient_service.dart';
import '../services/notification_service.dart';

class AppointmentsScreen extends StatefulWidget {
  const AppointmentsScreen({super.key});

  @override
  State<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends State<AppointmentsScreen> {
  final _authService = AuthService();
  final _dbService = DatabaseService.instance;
  final _notificationService = NotificationService.instance;

  List<DoctorAppointment> _appointments = [];
  List<DoctorPatientConnection> _connectedDoctors = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadAppointments();
    _loadConnectedDoctors();
  }

  /// Best-effort: connected doctors power the quick-select chips in the
  /// add-appointment dialog. Offline just means manual entry.
  Future<void> _loadConnectedDoctors() async {
    try {
      final connections =
          await DoctorPatientService.instance.getPatientConnections();
      if (mounted) {
        setState(() => _connectedDoctors =
            connections.where((c) => c.status == 'active').toList());
      }
    } catch (_) {}
  }

  Future<void> _loadAppointments() async {
    setState(() => _isLoading = true);
    try {
      final userId = _authService.currentUserId!;
      final appointments = await _dbService.getDoctorAppointments(userId);
      setState(() {
        _appointments = appointments;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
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

  Future<void> _showAddAppointmentDialog(
      [DoctorAppointment? appointment]) async {
    final isEditing = appointment != null;
    final doctorController =
        TextEditingController(text: appointment?.doctorName ?? '');
    final specialtyController =
        TextEditingController(text: appointment?.specialty ?? '');
    final locationController =
        TextEditingController(text: appointment?.location ?? '');
    final notesController =
        TextEditingController(text: appointment?.notes ?? '');
    DateTime appointmentDate = appointment?.appointmentDate ??
        DateTime.now().add(const Duration(days: 1));
    TimeOfDay appointmentTime = appointment != null
        ? TimeOfDay.fromDateTime(appointment.appointmentDate)
        : const TimeOfDay(hour: 9, minute: 0);
    bool isSaving = false;
    // Set when the user picks one of their connected doctors; that doctor
    // gets an alert when the appointment is saved.
    String? selectedDoctorId;

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(isEditing ? 'Edit Appointment' : 'Add Appointment'),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                if (_connectedDoctors.isNotEmpty) ...[
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Your doctors',
                        style: Theme.of(context).textTheme.bodySmall),
                  ),
                  const SizedBox(height: 8),
                  // Single scrolling row: stays one row tall no matter how
                  // many doctors the patient is connected to, so the form
                  // fields below never get pushed off screen.
                  SizedBox(
                    height: 40,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _connectedDoctors.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(width: 8),
                      itemBuilder: (_, i) {
                        final c = _connectedDoctors[i];
                        return ChoiceChip(
                          label: Text('Dr. ${c.doctorName ?? "?"}'),
                          selected: selectedDoctorId == c.doctorId,
                          onSelected: (_) => setDialogState(() {
                            selectedDoctorId = c.doctorId;
                            doctorController.text = c.doctorName ?? '';
                            if (c.doctorSpecialty != null) {
                              specialtyController.text = c.doctorSpecialty!;
                            }
                          }),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                TextField(
                  controller: doctorController,
                  onChanged: (_) {
                    // Manual edits break the link to the selected doctor
                    if (selectedDoctorId != null) {
                      setDialogState(() => selectedDoctorId = null);
                    }
                  },
                  decoration: const InputDecoration(
                    labelText: 'Doctor Name *',
                    prefixIcon: Icon(Icons.person),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: specialtyController,
                  decoration: const InputDecoration(
                    labelText: 'Specialty *',
                    prefixIcon: Icon(Icons.medical_services),
                  ),
                ),
                const SizedBox(height: 16),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Date'),
                  subtitle: Text(
                      DateFormat('MMMM d, y').format(appointmentDate)),
                  trailing: const Icon(Icons.calendar_today),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: appointmentDate,
                      firstDate: DateTime.now(),
                      lastDate:
                          DateTime.now().add(const Duration(days: 365)),
                    );
                    if (picked != null) {
                      setDialogState(() => appointmentDate = picked);
                    }
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Time'),
                  subtitle: Text(appointmentTime.format(context)),
                  trailing: const Icon(Icons.access_time),
                  onTap: () async {
                    final picked = await showTimePicker(
                      context: context,
                      initialTime: appointmentTime,
                    );
                    if (picked != null) {
                      setDialogState(() => appointmentTime = picked);
                    }
                  },
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: locationController,
                  decoration: const InputDecoration(
                    labelText: 'Location *',
                    prefixIcon: Icon(Icons.location_on),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: notesController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Notes (Optional)',
                    prefixIcon: Icon(Icons.note),
                  ),
                ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: isSaving
                  ? null
                  : () async {
                      if (doctorController.text.isEmpty ||
                          specialtyController.text.isEmpty ||
                          locationController.text.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Please fill in all required fields (*)'),
                            backgroundColor: AppTheme.accentCoral,
                          ),
                        );
                        return;
                      }
                      setDialogState(() => isSaving = true);
                      try {
                        final fullDateTime = DateTime(
                          appointmentDate.year,
                          appointmentDate.month,
                          appointmentDate.day,
                          appointmentTime.hour,
                          appointmentTime.minute,
                        );
                        final newAppointment = DoctorAppointment(
                          id: appointment?.id ??
                              '${_authService.currentUserId}_${DateTime.now().millisecondsSinceEpoch}',
                          userId: _authService.currentUserId!,
                          doctorName: doctorController.text.trim(),
                          specialty: specialtyController.text.trim(),
                          appointmentDate: fullDateTime,
                          location: locationController.text.trim(),
                          notes: notesController.text.isNotEmpty
                              ? notesController.text.trim()
                              : null,
                          reminderSet: true,
                          createdAt: appointment?.createdAt ?? DateTime.now(),
                          updatedAt: DateTime.now(),
                        );
                        await _dbService.saveDoctorAppointment(newAppointment);
                        await _notificationService.scheduleAppointmentReminder(
                          newAppointment.id,
                          newAppointment.doctorName,
                          newAppointment.appointmentDate,
                        );
                        // Alert the connected doctor and mirror the
                        // appointment to their dashboard (best-effort)
                        if (selectedDoctorId != null) {
                          final when = DateFormat('EEE, MMM d, h:mm a')
                              .format(fullDateTime);
                          DoctorPatientService.instance
                              .notifyDoctor(
                                doctorId: selectedDoctorId!,
                                type: 'appointment',
                                message: isEditing
                                    ? 'Appointment updated: $when at ${newAppointment.location}.'
                                    : 'New appointment booked: $when at ${newAppointment.location}.',
                              )
                              .catchError((_) {});
                          DoctorPatientService.instance
                              .shareAppointment(
                                appointmentId: newAppointment.id,
                                doctorId: selectedDoctorId!,
                                appointmentDate: fullDateTime,
                                location: newAppointment.location,
                              )
                              .catchError((_) {});
                        }
                        if (context.mounted) {
                          Navigator.of(context).pop();
                          _loadAppointments();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(isEditing
                                  ? 'Appointment updated'
                                  : 'Appointment added'),
                              backgroundColor: AppTheme.successGreen,
                            ),
                          );
                        }
                      } catch (e) {
                        setDialogState(() => isSaving = false);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(ErrorHelper.friendly(e)),
                              backgroundColor: AppTheme.accentCoral,
                            ),
                          );
                        }
                      }
                    },
              child: isSaving
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(
                              Colors.white)))
                  : Text(isEditing ? 'Update' : 'Add'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteAppointment(DoctorAppointment appointment) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Appointment'),
        content: const SizedBox(
          width: double.maxFinite,
          child: Text('Are you sure you want to delete this appointment?'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(
                foregroundColor: AppTheme.accentCoral),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await _dbService.deleteDoctorAppointment(appointment.id);
        await _notificationService.cancelAppointmentReminder(appointment.id);
        // Remove the doctor's mirrored copy if it was shared (best-effort)
        DoctorPatientService.instance
            .unshareAppointment(appointment.id)
            .catchError((_) {});
        await _loadAppointments();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Appointment deleted'),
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
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final upcoming = _appointments
        .where((a) => a.appointmentDate.isAfter(now))
        .toList()
      ..sort((a, b) =>
          a.appointmentDate.compareTo(b.appointmentDate));
    final past = _appointments
        .where((a) => a.appointmentDate.isBefore(now))
        .toList()
      ..sort((a, b) =>
          b.appointmentDate.compareTo(a.appointmentDate));

    return Scaffold(
      appBar: AppBar(title: const Text('Appointments')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadAppointments,
              child: _appointments.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.calendar_today_outlined,
                              size: 64, color: AppTheme.subtleGrey),
                          const SizedBox(height: 16),
                          Text(
                            'No appointments yet',
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(color: AppTheme.subtleGrey),
                          ),
                          const SizedBox(height: 8),
                          Text('Tap + to schedule one',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall),
                        ],
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.all(16.0),
                      children: [
                        if (upcoming.isNotEmpty) ...[
                          Text('Upcoming',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleLarge),
                          const SizedBox(height: 12),
                          ...upcoming.map((a) =>
                              _buildAppointmentCard(a, false)),
                          const SizedBox(height: 24),
                        ],
                        if (past.isNotEmpty) ...[
                          Text('Past',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleLarge),
                          const SizedBox(height: 12),
                          ...past.map((a) =>
                              _buildAppointmentCard(a, true)),
                        ],
                      ],
                    ),
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAddAppointmentDialog(),
        backgroundColor: AppTheme.primaryBlue,
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildAppointmentCard(
      DoctorAppointment appointment, bool isPast) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: () => _showAddAppointmentDialog(appointment),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: isPast
                      ? AppTheme.subtleGrey.withValues(alpha: 0.2)
                      : AppTheme.warningAmber.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      DateFormat('MMM')
                          .format(appointment.appointmentDate),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: isPast
                                ? AppTheme.subtleGrey
                                : AppTheme.warningAmber,
                          ),
                    ),
                    Text(
                      DateFormat('d').format(appointment.appointmentDate),
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            color: isPast
                                ? AppTheme.subtleGrey
                                : AppTheme.warningAmber,
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Dr. ${appointment.doctorName}',
                        style:
                            Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text(appointment.specialty,
                        style:
                            Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(Icons.access_time,
                            size: 14, color: AppTheme.subtleGrey),
                        const SizedBox(width: 4),
                        Text(
                          DateFormat('h:mm a')
                              .format(appointment.appointmentDate),
                          style:
                              Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(width: 12),
                        Icon(Icons.location_on,
                            size: 14, color: AppTheme.subtleGrey),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            appointment.location,
                            style:
                                Theme.of(context).textTheme.bodySmall,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline),
                color: AppTheme.accentCoral,
                onPressed: () => _deleteAppointment(appointment),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
