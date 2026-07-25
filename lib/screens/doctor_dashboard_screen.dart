import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/error_helper.dart';
import '../models/doctor_notification.dart';
import '../models/doctor_patient_connection.dart';
import '../models/refill_request.dart';
import '../services/doctor_patient_service.dart';
import '../services/notification_service.dart';
import 'patient_detail_screen.dart';
import 'settings_screen.dart';

class DoctorDashboardScreen extends StatefulWidget {
  const DoctorDashboardScreen({super.key});

  @override
  State<DoctorDashboardScreen> createState() => _DoctorDashboardScreenState();
}

class _DoctorDashboardScreenState extends State<DoctorDashboardScreen> {
  final _service = DoctorPatientService.instance;

  List<DoctorPatientConnection> _connections = [];
  List<DoctorNotification> _notifications = [];
  List<RefillRequest> _refillRequests = [];
  List<Map<String, dynamic>> _upcomingAppointments = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final showLowStock = prefs.getBool('doc_notify_low_stock') ?? true;
      final showMissedDoses = prefs.getBool('doc_notify_missed_doses') ?? true;

      final results = await Future.wait([
        _service.getDoctorConnections(),
        _service.getDoctorNotifications(),
        _service.getDoctorRefillRequests(),
        _service.getDoctorUpcomingAppointments(),
      ]);
      if (mounted) {
        setState(() {
          _connections = results[0] as List<DoctorPatientConnection>;
          // Apply the doctor's alert preferences from Settings.
          // Types without a preference toggle (e.g. appointments) always show.
          _notifications = (results[1] as List<DoctorNotification>)
              .where((n) => n.type == 'low_stock'
                  ? showLowStock
                  : n.type == 'missed_doses'
                      ? showMissedDoses
                      : true)
              .toList();
          _refillRequests = results[2] as List<RefillRequest>;
          _upcomingAppointments = results[3] as List<Map<String, dynamic>>;
          _isLoading = false;
        });
      }

      // Fire a local notification for alerts not yet brought to the
      // doctor's attention (device-level tracking, once per alert).
      final unreadIds =
          _notifications.where((n) => !n.read).map((n) => n.id).toSet();
      final alreadyNotified =
          (prefs.getStringList('doc_notified_alert_ids') ?? []).toSet();
      final fresh = unreadIds.difference(alreadyNotified);
      if (fresh.isNotEmpty) {
        await NotificationService.instance.showInstantNotification(
          'PillPal',
          fresh.length == 1
              ? 'You have a new patient alert.'
              : 'You have ${fresh.length} new patient alerts.',
        );
        await prefs.setStringList('doc_notified_alert_ids',
            unreadIds.union(alreadyNotified).take(200).toList());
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

  Future<void> _acceptConnection(DoctorPatientConnection conn) async {
    try {
      await _service.updateConnectionStatus(conn.id, 'active');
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

  Future<void> _dismissNotification(DoctorNotification notif) async {
    await _service.markNotificationRead(notif.id);
    setState(() {
      _notifications = _notifications
          .map((n) => n.id == notif.id ? n.copyWith(read: true) : n)
          .toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    final unread = _notifications.where((n) => !n.read).toList();
    final active = _connections.where((c) => c.status == 'active').toList();
    // Requests the patient sent to this doctor: the doctor acts on these.
    final pending = _connections
        .where((c) => c.status == 'pending' && c.initiatedBy == 'patient')
        .toList();
    // Requests this doctor sent: waiting on the patient.
    final awaitingPatient = _connections
        .where((c) => c.status == 'pending' && c.initiatedBy == 'doctor')
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Patients'),
        actions: [
          if (unread.isNotEmpty)
            Stack(
              children: [
                IconButton(
                  icon: const Icon(Icons.notifications_outlined),
                  onPressed: () => _showNotificationsSheet(unread),
                ),
                Positioned(
                  right: 8,
                  top: 8,
                  child: Container(
                    width: 16,
                    height: 16,
                    decoration: const BoxDecoration(
                      color: AppTheme.accentCoral,
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Text(
                        '${unread.length}',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ),
              ],
            )
          else
            IconButton(
              icon: const Icon(Icons.notifications_outlined),
              onPressed: () => _showNotificationsSheet([]),
            ),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const SettingsScreen()))
                .then((_) => _load()),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddPatientDialog,
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Add Patient'),
        backgroundColor: AppTheme.primaryBlue,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (pending.isNotEmpty) ...[
                    Text('Pending Requests',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    ...pending.map((c) => _buildPendingCard(c)),
                    const SizedBox(height: 24),
                  ],
                  if (_refillRequests.isNotEmpty) ...[
                    Text('Refill Requests',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    ..._refillRequests.map((r) => _buildRefillCard(r)),
                    const SizedBox(height: 24),
                  ],
                  if (_upcomingAppointments.isNotEmpty) ...[
                    Text('Upcoming Appointments',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    ..._upcomingAppointments
                        .map((a) => _buildAppointmentCard(a)),
                    const SizedBox(height: 24),
                  ],
                  if (awaitingPatient.isNotEmpty) ...[
                    Text('Awaiting Patient Approval',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    ...awaitingPatient.map((c) => Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                          child: ListTile(
                            leading: const CircleAvatar(
                                child: Icon(Icons.hourglass_top_outlined)),
                            title: Text(c.patientName ?? 'Patient'),
                            subtitle: Text(c.patientUsername != null
                                ? '@${c.patientUsername}'
                                : 'Waiting for approval'),
                            trailing: const Icon(Icons.access_time,
                                color: AppTheme.warningAmber),
                          ),
                        )),
                    const SizedBox(height: 24),
                  ],
                  Text('Active Patients',
                      style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 12),
                  if (active.isEmpty)
                    _buildEmpty()
                  else
                    ...active.map((c) => _buildPatientCard(c)),
                  const SizedBox(height: 80),
                ],
              ),
            ),
    );
  }

  Widget _buildEmpty() {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          children: [
            Icon(Icons.people_outline, size: 48, color: AppTheme.subtleGrey),
            const SizedBox(height: 12),
            Text(
              'No active patients yet.',
              style: Theme.of(context)
                  .textTheme
                  .bodyLarge
                  ?.copyWith(color: AppTheme.subtleGrey),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Patients connect to you by searching your name.',
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPendingCard(DoctorPatientConnection conn) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.person_outline)),
        title: Text(conn.patientName ?? 'Unknown Patient'),
        subtitle: Text(conn.patientEmail ?? ''),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton(
              onPressed: () => _acceptConnection(conn),
              child: const Text('Accept'),
            ),
            TextButton(
              onPressed: () async {
                // 'declined' (not 'removed') so the patient can see the
                // outcome and choose to re-request.
                await _service.updateConnectionStatus(conn.id, 'declined');
                await _load();
              },
              style: TextButton.styleFrom(foregroundColor: AppTheme.accentCoral),
              child: const Text('Decline'),
            ),
          ],
        ),
      ),
    );
  }

  /// Look a patient up by their exact username and send them a request.
  /// Exact match only: doctors cannot browse or enumerate patients.
  Future<void> _showAddPatientDialog() async {
    final controller = TextEditingController();
    Map<String, dynamic>? result;
    bool searched = false;
    bool busy = false;

    await showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Add Patient'),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Ask your patient for their PillPal username, then enter it '
                  'exactly below. They will be asked to approve the request.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: controller,
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  decoration: const InputDecoration(
                    labelText: 'Username',
                    prefixText: '@',
                    prefixIcon: Icon(Icons.alternate_email),
                  ),
                  onChanged: (_) {
                    if (searched) setDialogState(() => searched = false);
                  },
                ),
                const SizedBox(height: 16),
                if (busy)
                  const Center(child: CircularProgressIndicator())
                else if (searched && result == null)
                  Row(
                    children: [
                      const Icon(Icons.search_off,
                          size: 18, color: AppTheme.subtleGrey),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text('No patient found with that username.',
                            style: Theme.of(context).textTheme.bodySmall),
                      ),
                    ],
                  )
                else if (result != null)
                  Card(
                    margin: EdgeInsets.zero,
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor:
                            AppTheme.primaryBlue.withValues(alpha: 0.12),
                        child: Text(
                          (result!['name'] as String? ?? '?')[0].toUpperCase(),
                          style: const TextStyle(
                              color: AppTheme.primaryBlue,
                              fontWeight: FontWeight.bold),
                        ),
                      ),
                      title: Text(result!['name'] as String? ?? 'Patient'),
                      subtitle: Text('@${result!['username']}'),
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            if (result == null)
              ElevatedButton(
                onPressed: busy
                    ? null
                    : () async {
                        if (controller.text.trim().isEmpty) return;
                        setDialogState(() => busy = true);
                        try {
                          final found = await _service
                              .findPatientByUsername(controller.text);
                          setDialogState(() {
                            result = found;
                            searched = true;
                            busy = false;
                          });
                        } catch (e) {
                          setDialogState(() {
                            busy = false;
                            searched = true;
                            result = null;
                          });
                        }
                      },
                child: const Text('Search'),
              )
            else
              ElevatedButton(
                onPressed: busy
                    ? null
                    : () async {
                        setDialogState(() => busy = true);
                        try {
                          await _service.requestConnectionToPatient(
                              result!['id'] as String);
                          if (dialogContext.mounted) {
                            Navigator.of(dialogContext).pop();
                          }
                          await _load();
                          if (mounted) {
                            ScaffoldMessenger.of(context)
                                .showSnackBar(const SnackBar(
                              content: Text(
                                  'Request sent. The patient must approve it '
                                  'before you can see their data.'),
                              backgroundColor: AppTheme.successGreen,
                            ));
                          }
                        } catch (e) {
                          setDialogState(() => busy = false);
                          if (dialogContext.mounted) {
                            ScaffoldMessenger.of(dialogContext)
                                .showSnackBar(SnackBar(
                              content: Text(ErrorHelper.friendly(e)),
                              backgroundColor: AppTheme.accentCoral,
                            ));
                          }
                        }
                      },
                child: const Text('Send Request'),
              ),
          ],
        ),
      ),
    );
    controller.dispose();
  }

  Future<void> _resolveRefill(RefillRequest request, String status) async {
    try {
      await _service.resolveRefillRequest(request.id, status);
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(status == 'approved'
              ? 'Refill approved. The patient will be notified.'
              : 'Refill declined. The patient will be notified.'),
          backgroundColor: status == 'approved'
              ? AppTheme.successGreen
              : AppTheme.warningAmber,
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(ErrorHelper.friendly(e)),
          backgroundColor: AppTheme.accentCoral,
        ));
      }
    }
  }

  Widget _buildRefillCard(RefillRequest request) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        leading: const CircleAvatar(
          backgroundColor: Color(0x22FFA000),
          child: Icon(Icons.local_pharmacy_outlined,
              color: AppTheme.warningAmber),
        ),
        title: Text(request.medicationName),
        subtitle: Text('Requested by ${request.patientName ?? "patient"}'),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton(
              onPressed: () => _resolveRefill(request, 'approved'),
              child: const Text('Approve'),
            ),
            TextButton(
              onPressed: () => _resolveRefill(request, 'denied'),
              style:
                  TextButton.styleFrom(foregroundColor: AppTheme.accentCoral),
              child: const Text('Deny'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAppointmentCard(Map<String, dynamic> appt) {
    final date = DateTime.parse(appt['appointment_date'] as String).toLocal();
    final patient = appt['patient'] as Map<String, dynamic>?;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        leading: Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: AppTheme.warningAmber.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(DateFormat('MMM').format(date),
                  style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.warningAmber)),
              Text(DateFormat('d').format(date),
                  style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.warningAmber)),
            ],
          ),
        ),
        title: Text(patient?['name'] as String? ?? 'Patient'),
        subtitle: Text(
            '${DateFormat('h:mm a').format(date)} · ${appt['location']}'),
      ),
    );
  }

  Widget _buildPatientCard(DoctorPatientConnection conn) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => Navigator.of(context)
            .push(MaterialPageRoute(
              builder: (_) => PatientDetailScreen(connection: conn),
            ))
            .then((_) => _load()),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: AppTheme.primaryBlue.withValues(alpha: 0.12),
                child: Text(
                  (conn.patientName ?? '?')[0].toUpperCase(),
                  style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primaryBlue,
                      fontSize: 18),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(conn.patientName ?? 'Unknown',
                        style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: 2),
                    Text(conn.patientEmail ?? '',
                        style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppTheme.subtleGrey),
            ],
          ),
        ),
      ),
    );
  }

  void _showNotificationsSheet(List<DoctorNotification> unread) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.5,
        maxChildSize: 0.85,
        builder: (_, controller) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Alerts',
                      style: Theme.of(context).textTheme.titleLarge),
                  if (unread.isNotEmpty)
                    TextButton(
                      onPressed: () async {
                        for (final n in unread) {
                          await _dismissNotification(n);
                        }
                        if (mounted) Navigator.pop(context);
                      },
                      child: const Text('Mark all read'),
                    ),
                ],
              ),
            ),
            Expanded(
              child: unread.isEmpty
                  ? Center(
                      child: Text('No new alerts.',
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(color: AppTheme.subtleGrey)),
                    )
                  : ListView.separated(
                      controller: controller,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: unread.length,
                      separatorBuilder: (context, index) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final n = unread[i];
                        return ListTile(
                          leading: Icon(
                            n.type == 'low_stock'
                                ? Icons.medication_outlined
                                : n.type == 'appointment'
                                    ? Icons.calendar_today_outlined
                                    : n.type == 'panic'
                                        ? Icons.emergency_outlined
                                        : Icons.warning_amber_rounded,
                            color: n.type == 'low_stock'
                                ? AppTheme.warningAmber
                                : n.type == 'appointment'
                                    ? AppTheme.primaryBlue
                                    : AppTheme.accentCoral,
                            size: n.type == 'panic' ? 28 : 24,
                          ),
                          title: Text(n.patientName ?? 'Patient'),
                          subtitle: Text(n.message),
                          trailing: Text(
                            DateFormat('MMM d').format(n.createdAt),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          onTap: () => _dismissNotification(n),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
