import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/error_helper.dart';
import '../models/doctor_patient_connection.dart';
import '../models/user_profile.dart';
import '../services/doctor_patient_service.dart';

class ConnectDoctorScreen extends StatefulWidget {
  const ConnectDoctorScreen({super.key});

  @override
  State<ConnectDoctorScreen> createState() => _ConnectDoctorScreenState();
}

class _ConnectDoctorScreenState extends State<ConnectDoctorScreen> {
  final _service = DoctorPatientService.instance;
  final _searchController = TextEditingController();

  List<UserProfile> _results = [];
  List<DoctorPatientConnection> _myConnections = [];
  bool _isSearching = false;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadConnections();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadConnections() async {
    setState(() => _isLoading = true);
    try {
      final conns = await _service.getPatientConnections();
      if (mounted) setState(() { _myConnections = conns; _isLoading = false; });
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _search(String query) async {
    if (query.trim().length < 2) {
      setState(() => _results = []);
      return;
    }
    setState(() => _isSearching = true);
    try {
      final doctors = await _service.searchDoctors(query.trim());
      if (mounted) setState(() { _results = doctors; _isSearching = false; });
    } catch (e) {
      if (mounted) {
        setState(() => _isSearching = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(ErrorHelper.friendly(e)),
          backgroundColor: AppTheme.accentCoral,
        ));
      }
    }
  }

  Future<void> _connect(UserProfile doctor) async {
    try {
      await _service.requestConnection(doctor.id);
      await _loadConnections();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Request sent. Waiting for doctor to accept.'),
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
    }
  }

  Future<void> _disconnect(DoctorPatientConnection conn) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Remove Doctor?'),
        content: SizedBox(
          width: double.maxFinite,
          child: Text(
              '${conn.doctorName ?? "This doctor"} will no longer see your data.'),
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
    if (confirmed != true) return;
    await _service.removeConnection(conn.id);
    await _loadConnections();
  }

  String _connectionStatus(String doctorId) {
    final conn = _myConnections.where((c) => c.doctorId == doctorId).firstOrNull;
    if (conn == null) return 'none';
    return conn.status;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My Doctors')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: TextField(
                    controller: _searchController,
                    onChanged: _search,
                    decoration: InputDecoration(
                      hintText: 'Search doctors by name or email',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _isSearching
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2)),
                            )
                          : null,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
                Expanded(
                  child: _searchController.text.isEmpty
                      ? _buildMyDoctorsList()
                      : _buildSearchResults(),
                ),
              ],
            ),
    );
  }

  Widget _buildMyDoctorsList() {
    final active = _myConnections.where((c) => c.status == 'active').toList();
    // Requests this patient sent: waiting on the doctor.
    final pending = _myConnections
        .where((c) => c.status == 'pending' && c.initiatedBy == 'patient')
        .toList();
    // Requests a doctor sent to this patient: the patient acts on these.
    final incoming = _myConnections
        .where((c) => c.status == 'pending' && c.initiatedBy == 'doctor')
        .toList();
    final declined =
        _myConnections.where((c) => c.status == 'declined').toList();
    final endedByDoctor =
        _myConnections.where((c) => c.status == 'removed_by_doctor').toList();

    if (active.isEmpty &&
        pending.isEmpty &&
        incoming.isEmpty &&
        declined.isEmpty &&
        endedByDoctor.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.medical_services_outlined,
                  size: 48, color: AppTheme.subtleGrey),
              const SizedBox(height: 12),
              Text(
                'No doctors connected yet.',
                style: Theme.of(context)
                    .textTheme
                    .bodyLarge
                    ?.copyWith(color: AppTheme.subtleGrey),
              ),
              const SizedBox(height: 8),
              Text(
                'Search above to find and add your doctor.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (incoming.isNotEmpty) ...[
          Text('Requests for You',
              style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          ...incoming.map((c) => _buildIncomingTile(c)),
          const SizedBox(height: 16),
        ],
        if (pending.isNotEmpty) ...[
          Text('Pending', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          ...pending.map((c) => _buildConnectionTile(c)),
          const SizedBox(height: 16),
        ],
        if (active.isNotEmpty) ...[
          Text('Connected', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          ...active.map((c) => _buildConnectionTile(c)),
          const SizedBox(height: 16),
        ],
        if (declined.isNotEmpty) ...[
          Text('Declined', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          ...declined.map((c) => _buildDeclinedTile(c)),
          const SizedBox(height: 16),
        ],
        if (endedByDoctor.isNotEmpty) ...[
          Text('Ended', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          ...endedByDoctor.map((c) => _buildEndedTile(c)),
        ],
      ],
    );
  }

  /// A doctor asked to connect: the patient decides. Nothing is shared
  /// until they accept.
  Widget _buildIncomingTile(DoctorPatientConnection conn) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: AppTheme.primaryBlue.withValues(alpha: 0.1),
                  child: Text(
                    (conn.doctorName ?? '?')[0].toUpperCase(),
                    style: const TextStyle(
                        color: AppTheme.primaryBlue,
                        fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Dr. ${conn.doctorName ?? "Unknown"}',
                          style: Theme.of(context).textTheme.titleSmall),
                      Text(
                        conn.doctorSpecialty ??
                            'wants to add you as a patient',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'If you accept, this doctor can see your medications and '
              'adherence history. You can disconnect at any time.',
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: AppTheme.subtleGrey),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () async {
                    await _service.updateConnectionStatus(conn.id, 'declined');
                    await _loadConnections();
                  },
                  style: TextButton.styleFrom(
                      foregroundColor: AppTheme.accentCoral),
                  child: const Text('Decline'),
                ),
                TextButton(
                  onPressed: () async {
                    await _service.updateConnectionStatus(conn.id, 'active');
                    await _loadConnections();
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: Text(
                            'Connected to Dr. ${conn.doctorName ?? "your doctor"}.'),
                        backgroundColor: AppTheme.successGreen,
                      ));
                    }
                  },
                  child: const Text('Accept'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEndedTile(DoctorPatientConnection conn) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: AppTheme.subtleGrey.withValues(alpha: 0.15),
          child: Text(
            (conn.doctorName ?? '?')[0].toUpperCase(),
            style: const TextStyle(
                color: AppTheme.subtleGrey, fontWeight: FontWeight.bold),
          ),
        ),
        title: Text('Dr. ${conn.doctorName ?? "Unknown"}'),
        subtitle: const Text('Connection ended by doctor'),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton(
              onPressed: () async {
                await _service.requestConnection(conn.doctorId);
                await _loadConnections();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                    content: Text('Reconnection request sent.'),
                    backgroundColor: AppTheme.successGreen,
                  ));
                }
              },
              child: const Text('Reconnect'),
            ),
            IconButton(
              tooltip: 'Dismiss',
              icon: const Icon(Icons.close,
                  size: 18, color: AppTheme.subtleGrey),
              onPressed: () async {
                await _service.removeConnection(conn.id);
                await _loadConnections();
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDeclinedTile(DoctorPatientConnection conn) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: AppTheme.accentCoral.withValues(alpha: 0.1),
          child: Text(
            (conn.doctorName ?? '?')[0].toUpperCase(),
            style: const TextStyle(
                color: AppTheme.accentCoral, fontWeight: FontWeight.bold),
          ),
        ),
        title: Text('Dr. ${conn.doctorName ?? "Unknown"}'),
        subtitle: const Text('Request declined'),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton(
              onPressed: () async {
                await _service.requestConnection(conn.doctorId);
                await _loadConnections();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                    content: Text('Request sent again.'),
                    backgroundColor: AppTheme.successGreen,
                  ));
                }
              },
              child: const Text('Re-request'),
            ),
            IconButton(
              tooltip: 'Dismiss',
              icon: const Icon(Icons.close, size: 18, color: AppTheme.subtleGrey),
              onPressed: () async {
                await _service.removeConnection(conn.id);
                await _loadConnections();
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildConnectionTile(DoctorPatientConnection conn) {
    final isPending = conn.status == 'pending';
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: AppTheme.primaryBlue.withValues(alpha: 0.1),
          child: Text(
            (conn.doctorName ?? '?')[0].toUpperCase(),
            style: const TextStyle(
                color: AppTheme.primaryBlue, fontWeight: FontWeight.bold),
          ),
        ),
        title: Text('Dr. ${conn.doctorName ?? "Unknown"}'),
        subtitle: Text(isPending ? 'Request pending' : 'Connected'),
        trailing: isPending
            ? const Icon(Icons.access_time, color: AppTheme.warningAmber)
            : IconButton(
                icon: const Icon(Icons.link_off, color: AppTheme.subtleGrey),
                onPressed: () => _disconnect(conn),
              ),
      ),
    );
  }

  Widget _buildSearchResults() {
    final query = _searchController.text;
    if (_results.isEmpty && !_isSearching) {
      return Center(
        child: Text(
          query.length < 2
              ? 'Type at least 2 characters to search.'
              : 'No doctors found.',
          style: Theme.of(context)
              .textTheme
              .bodyMedium
              ?.copyWith(color: AppTheme.subtleGrey),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _results.length,
      itemBuilder: (_, i) {
        final doctor = _results[i];
        final status = _connectionStatus(doctor.id);
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: AppTheme.primaryBlue.withValues(alpha: 0.1),
              child: Text(
                doctor.name[0].toUpperCase(),
                style: const TextStyle(
                    color: AppTheme.primaryBlue, fontWeight: FontWeight.bold),
              ),
            ),
            title: Text('Dr. ${doctor.name}'),
            subtitle: Text(doctor.specialty != null
                ? [doctor.specialty, doctor.clinic]
                    .where((s) => s != null)
                    .join(' · ')
                : doctor.email),
            trailing: _buildConnectButton(doctor, status),
          ),
        );
      },
    );
  }

  Widget _buildConnectButton(UserProfile doctor, String status) {
    switch (status) {
      case 'active':
        return const Chip(
          label: Text('Connected'),
          backgroundColor: AppTheme.successGreen,
          labelStyle: TextStyle(color: Colors.white, fontSize: 12),
        );
      case 'pending':
        return const Chip(
          label: Text('Pending'),
          backgroundColor: AppTheme.warningAmber,
          labelStyle: TextStyle(color: Colors.white, fontSize: 12),
        );
      default:
        return TextButton(
          onPressed: () => _connect(doctor),
          child: const Text('Connect'),
        );
    }
  }
}
