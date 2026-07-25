import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/error_helper.dart';
import '../models/medication.dart';
import '../services/auth_service.dart';
import '../services/database_service.dart';
import '../services/doctor_patient_service.dart';
import '../services/notification_service.dart';
import 'add_medication_screen.dart';

class MedicationsListScreen extends StatefulWidget {
  const MedicationsListScreen({super.key});

  @override
  State<MedicationsListScreen> createState() =>
      _MedicationsListScreenState();
}

class _MedicationsListScreenState extends State<MedicationsListScreen> {
  final _authService = AuthService();
  final _dbService = DatabaseService.instance;
  final _notificationService = NotificationService.instance;

  List<Medication> _medications = [];
  List<Medication> _filteredMedications = [];
  bool _isLoading = true;
  String _selectedFilter = 'All';
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadMedications();
    _searchController.addListener(_filterMedications);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadMedications() async {
    setState(() => _isLoading = true);
    try {
      final userId = _authService.currentUserId!;
      final medications = await _dbService.getMedications(userId);
      setState(() {
        _medications = medications;
        _filteredMedications = medications;
        _isLoading = false;
      });
      _filterMedications();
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

  void _filterMedications() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _filteredMedications = _medications.where((med) {
        final matchesSearch = med.name.toLowerCase().contains(query) ||
            med.dosage.toLowerCase().contains(query);
        final matchesFilter = _selectedFilter == 'All' ||
            (_selectedFilter == 'Active' && med.status == 'active') ||
            (_selectedFilter == 'Paused' && med.status == 'paused') ||
            (_selectedFilter == 'Completed' && med.status == 'completed');
        return matchesSearch && matchesFilter;
      }).toList();
    });
  }

  Future<void> _deleteMedication(Medication medication) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Medication'),
        content: SizedBox(
          width: double.maxFinite,
          child: Text('Are you sure you want to delete ${medication.name}?'),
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
        await _dbService.deleteMedication(medication.id);
        await _notificationService.cancelMedicationReminders(medication.id);
        await _loadMedications();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Medication deleted'),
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

  Future<void> _updateMedicationStatus(
      Medication medication, String newStatus) async {
    try {
      final updatedMedication = medication.copyWith(
        status: newStatus,
        updatedAt: DateTime.now(),
      );
      await _dbService.updateMedication(updatedMedication);
      // Push the new status so a connected doctor is not left looking at a
      // medication the patient has already paused or finished.
      DoctorPatientService.instance
          .syncMedications([updatedMedication]).catchError((_) {});
      if (newStatus == 'paused' || newStatus == 'completed') {
        await _notificationService.cancelMedicationReminders(medication.id);
      } else {
        await _notificationService
            .scheduleMedicationReminders(updatedMedication);
      }
      await _loadMedications();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${medication.name} set to $newStatus'),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My Medications')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Search medications...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: _searchController.clear,
                          )
                        : null,
                  ),
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children:
                        ['All', 'Active', 'Paused', 'Completed'].map((f) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 8.0),
                        child: FilterChip(
                          label: Text(f),
                          selected: _selectedFilter == f,
                          onSelected: (selected) {
                            setState(() => _selectedFilter = f);
                            _filterMedications();
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _filteredMedications.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.medication_outlined,
                                size: 64, color: AppTheme.subtleGrey),
                            const SizedBox(height: 16),
                            Text(
                              _searchController.text.isNotEmpty
                                  ? 'No medications found'
                                  : 'No medications yet',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(color: AppTheme.subtleGrey),
                            ),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _loadMedications,
                        child: ListView.builder(
                          padding:
                              const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: _filteredMedications.length,
                          itemBuilder: (context, index) =>
                              _buildMedicationCard(
                                  _filteredMedications[index]),
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildMedicationCard(Medication medication) {
    Color statusColor;
    IconData statusIcon;

    switch (medication.status) {
      case 'active':
        statusColor = AppTheme.successGreen;
        statusIcon = Icons.check_circle;
        break;
      case 'paused':
        statusColor = AppTheme.warningAmber;
        statusIcon = Icons.pause_circle;
        break;
      case 'completed':
        statusColor = AppTheme.subtleGrey;
        statusIcon = Icons.done_all;
        break;
      default:
        statusColor = AppTheme.primaryBlue;
        statusIcon = Icons.medication;
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: () {
          Navigator.of(context)
              .push(MaterialPageRoute(
                  builder: (_) =>
                      AddMedicationScreen(medication: medication)))
              .then((_) => _loadMedications());
        },
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child:
                        Icon(statusIcon, color: statusColor, size: 28),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(medication.name,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium),
                        const SizedBox(height: 4),
                        Text('${medication.dosage} · ${medication.type}',
                            style:
                                Theme.of(context).textTheme.bodySmall),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    onSelected: (value) {
                      if (value == 'delete') {
                        _deleteMedication(medication);
                      } else {
                        _updateMedicationStatus(medication, value);
                      }
                    },
                    itemBuilder: (context) => [
                      if (medication.status != 'active')
                        const PopupMenuItem(
                          value: 'active',
                          child: Row(children: [
                            Icon(Icons.play_arrow, size: 20),
                            SizedBox(width: 8),
                            Text('Activate'),
                          ]),
                        ),
                      if (medication.status != 'paused')
                        const PopupMenuItem(
                          value: 'paused',
                          child: Row(children: [
                            Icon(Icons.pause, size: 20),
                            SizedBox(width: 8),
                            Text('Pause'),
                          ]),
                        ),
                      if (medication.status != 'completed')
                        const PopupMenuItem(
                          value: 'completed',
                          child: Row(children: [
                            Icon(Icons.done_all, size: 20),
                            SizedBox(width: 8),
                            Text('Complete'),
                          ]),
                        ),
                      const PopupMenuItem(
                        value: 'delete',
                        child: Row(children: [
                          Icon(Icons.delete,
                              size: 20, color: AppTheme.accentCoral),
                          SizedBox(width: 8),
                          Text('Delete',
                              style: TextStyle(
                                  color: AppTheme.accentCoral)),
                        ]),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: medication.reminderTimes.map((time) {
                  return Chip(
                    label: Text(time),
                    backgroundColor:
                        AppTheme.primaryBlue.withValues(alpha: 0.1),
                    labelStyle: const TextStyle(
                        color: AppTheme.primaryBlue, fontSize: 12),
                    visualDensity: VisualDensity.compact,
                  );
                }).toList(),
              ),
              if (medication.remainingPills != null) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(Icons.inventory_2,
                        size: 16, color: AppTheme.subtleGrey),
                    const SizedBox(width: 4),
                    Text(
                      '${medication.remainingPills} / ${medication.totalPills} remaining',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
