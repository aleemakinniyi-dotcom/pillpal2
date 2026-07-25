import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/error_helper.dart';
import '../models/user_profile.dart';
import '../services/auth_service.dart';
import '../services/database_service.dart';
import '../services/notification_service.dart';
import '../main.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _authService = AuthService();
  final _dbService = DatabaseService.instance;
  final _notificationService = NotificationService.instance;

  UserProfile? _userProfile;
  bool _isLoading = true;
  bool _isUploadingAvatar = false;
  ReminderStyle _reminderStyle = ReminderStyle.notification;

  // Doctor alert preferences (device-local; filter the dashboard alerts)
  bool _notifyLowStock = true;
  bool _notifyMissedDoses = true;

  @override
  void initState() {
    super.initState();
    _loadProfile();
    _loadDoctorAlertPrefs();
    // Singleton already has the correct style from main.dart startup
    _reminderStyle = _notificationService.reminderStyle;
  }

  Future<void> _loadDoctorAlertPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _notifyLowStock = prefs.getBool('doc_notify_low_stock') ?? true;
        _notifyMissedDoses = prefs.getBool('doc_notify_missed_doses') ?? true;
      });
    }
  }

  Future<void> _setDoctorAlertPref(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
  }

  Future<void> _setReminderStyle(ReminderStyle style) async {
    setState(() => _reminderStyle = style);
    _notificationService.reminderStyle = style;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        'reminder_style', style == ReminderStyle.alarm ? 'alarm' : 'notification');

    // Android 14+ needs an explicit grant before full-screen alarms can
    // wake the screen; opens the system settings page if not yet granted.
    if (style == ReminderStyle.alarm) {
      await _notificationService.requestFullScreenIntentPermission();
    }

    // Reschedule all active medications so they use the new style.
    try {
      final userId = _authService.currentUserId!;
      final medications = await _dbService.getActiveMedications(userId);
      for (final med in medications) {
      await _notificationService.scheduleMedicationReminders(med);
      }
    } catch (_) {
      // Non-fatal — preferences still saved.
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(style == ReminderStyle.alarm
              ? 'Alarm mode enabled. Reminders will wake your screen.'
              : 'Notification mode enabled'),
          backgroundColor: AppTheme.successGreen,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _loadProfile() async {
    setState(() => _isLoading = true);
    try {
      final userId = _authService.currentUserId!;
      UserProfile? profile = await _dbService.getUserProfile(userId);
      profile ??= await _authService.getUserProfile(userId);
      if (profile != null) await _dbService.saveUserProfile(profile);
      setState(() {
        _userProfile = profile;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  // ── Avatar ──────────────────────────────────────────────────────────────

  Future<void> _pickAndUploadAvatar() async {
    if (_userProfile == null) return;
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 512,
      maxHeight: 512,
      imageQuality: 85,
    );
    if (picked == null || !mounted) return;

    setState(() => _isUploadingAvatar = true);
    try {
      final userId = _authService.currentUserId!;
      final bytes = await picked.readAsBytes();
      final ext = picked.path.split('.').last.toLowerCase();
      final safeExt = (ext == 'jpg') ? 'jpeg' : ext;

      final url = await _authService.uploadAvatar(userId, bytes, safeExt);

      final updatedProfile = _userProfile!.copyWith(
        avatarUrl: url,
        updatedAt: DateTime.now(),
      );
      await _authService.updateUserProfile(updatedProfile);
      await _dbService.updateUserProfile(updatedProfile);

      if (mounted) setState(() => _userProfile = updatedProfile);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Avatar upload failed: ${ErrorHelper.friendly(e)}'),
            backgroundColor: AppTheme.accentCoral,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploadingAvatar = false);
    }
  }

  // ── Edit profile sheet ───────────────────────────────────────────────────

  void _openEditProfileSheet() {
    if (_userProfile == null) return;

    final nameController = TextEditingController(text: _userProfile!.name);
    final ageController =
        TextEditingController(text: _userProfile!.age?.toString() ?? '');
    final conditionsController =
        TextEditingController(text: _userProfile!.medicalConditions ?? '');
    final allergiesController =
        TextEditingController(text: _userProfile!.allergies ?? '');
    final contactController =
        TextEditingController(text: _userProfile!.emergencyContact ?? '');
    final phoneController = TextEditingController(
        text: _userProfile!.emergencyContactPhone ?? '');
    final usernameController =
        TextEditingController(text: _userProfile!.username ?? '');
    final specialtyController =
        TextEditingController(text: _userProfile!.specialty ?? '');
    final clinicController =
        TextEditingController(text: _userProfile!.clinic ?? '');
    bool isSaving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(builder: (context, setSheetState) {
          return Container(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            padding: EdgeInsets.fromLTRB(
              24, 16, 24,
              MediaQuery.of(context).viewInsets.bottom + 24,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 20),
                      decoration: BoxDecoration(
                        color: AppTheme.dividerGrey,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Text('Edit Profile',
                      style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 20),
                  TextField(
                    controller: nameController,
                    decoration: const InputDecoration(
                      labelText: 'Name',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: usernameController,
                    decoration: const InputDecoration(
                      labelText: 'Username',
                      prefixText: '@',
                      prefixIcon: Icon(Icons.alternate_email),
                      helperText: 'How doctors find you. Must be unique.',
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(
                          RegExp(r'[a-zA-Z0-9._-]')),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: ageController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Age',
                      prefixIcon: Icon(Icons.cake_outlined),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: conditionsController,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Medical Conditions',
                      prefixIcon: Icon(Icons.health_and_safety_outlined),
                      hintText: 'e.g. Diabetes, Hypertension',
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: allergiesController,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Allergies',
                      prefixIcon: Icon(Icons.warning_amber_outlined),
                      hintText: 'e.g. Penicillin, Peanuts',
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: contactController,
                    decoration: const InputDecoration(
                      labelText: 'Emergency Contact Name',
                      prefixIcon: Icon(Icons.contact_phone_outlined),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Emergency Contact Phone',
                      prefixIcon: Icon(Icons.phone_outlined),
                    ),
                  ),
                  if (_userProfile!.isDoctor) ...[
                    const SizedBox(height: 16),
                    TextField(
                      controller: specialtyController,
                      decoration: const InputDecoration(
                        labelText: 'Specialty',
                        prefixIcon: Icon(Icons.medical_information_outlined),
                        hintText: 'e.g. Cardiology, General Practice',
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: clinicController,
                      decoration: const InputDecoration(
                        labelText: 'Clinic / Hospital',
                        prefixIcon: Icon(Icons.local_hospital_outlined),
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  SizedBox(
                    height: 50,
                    child: ElevatedButton(
                      onPressed: isSaving
                          ? null
                          : () async {
                              setSheetState(() => isSaving = true);
                              try {
                                // Build directly so cleared fields become
                                // null instead of keeping old values via ??.
                                final updatedProfile = UserProfile(
                                  id: _userProfile!.id,
                                  email: _userProfile!.email,
                                  role: _userProfile!.role,
                                  username:
                                      usernameController.text.trim().isNotEmpty
                                          ? usernameController.text
                                              .trim()
                                              .toLowerCase()
                                          : _userProfile!.username,
                                  avatarUrl: _userProfile!.avatarUrl,
                                  createdAt: _userProfile!.createdAt,
                                  name: nameController.text.trim(),
                                  age: ageController.text.isNotEmpty
                                      ? int.tryParse(ageController.text)
                                      : null,
                                  medicalConditions:
                                      conditionsController.text.isNotEmpty
                                          ? conditionsController.text.trim()
                                          : null,
                                  allergies:
                                      allergiesController.text.isNotEmpty
                                          ? allergiesController.text.trim()
                                          : null,
                                  emergencyContact:
                                      contactController.text.isNotEmpty
                                          ? contactController.text.trim()
                                          : null,
                                  emergencyContactPhone:
                                      phoneController.text.isNotEmpty
                                          ? phoneController.text.trim()
                                          : null,
                                  specialty:
                                      specialtyController.text.isNotEmpty
                                          ? specialtyController.text.trim()
                                          : null,
                                  clinic: clinicController.text.isNotEmpty
                                      ? clinicController.text.trim()
                                      : null,
                                  updatedAt: DateTime.now(),
                                );
                                // Remote first: it enforces username
                                // uniqueness, so a rejected change never
                                // reaches the local copy.
                                await _authService
                                    .updateUserProfile(updatedProfile);
                                await _dbService
                                    .updateUserProfile(updatedProfile);
                                setState(
                                    () => _userProfile = updatedProfile);
                                if (context.mounted) {
                                  Navigator.of(sheetContext).pop();
                                  ScaffoldMessenger.of(context)
                                      .showSnackBar(const SnackBar(
                                    content:
                                        Text('Profile updated successfully'),
                                    backgroundColor: AppTheme.successGreen,
                                  ));
                                }
                              } catch (e) {
                                setSheetState(() => isSaving = false);
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context)
                                      .showSnackBar(SnackBar(
                                    content: Text(ErrorHelper.friendly(e)),
                                    backgroundColor: AppTheme.accentCoral,
                                  ));
                                }
                              }
                            },
                      child: isSaving
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                      Colors.white)),
                            )
                          : const Text('Save Changes'),
                    ),
                  ),
                ],
              ),
            ),
          );
        });
      },
    );
  }

  // ── Cloud backup ─────────────────────────────────────────────────────────

  Future<void> _backupToCloud() async {
    try {
      final userId = _authService.currentUserId!;
      final jsonData = await _dbService.exportData(userId);
      await _authService.saveCloudBackup(userId, jsonData);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Backed up to cloud ✓'),
          backgroundColor: AppTheme.successGreen,
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Backup failed: ${ErrorHelper.friendly(e)}'),
          backgroundColor: AppTheme.accentCoral,
        ));
      }
    }
  }

  Future<void> _restoreFromCloud() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Restore from Cloud'),
        content: const SizedBox(
          width: double.maxFinite,
          child: Text(
              'This will overwrite your local data with the cloud backup. Continue?'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: TextButton.styleFrom(
                  foregroundColor: AppTheme.primaryBlue),
              child: const Text('Restore')),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      final userId = _authService.currentUserId!;
      final jsonData = await _authService.fetchCloudBackup(userId);
      if (jsonData == null || jsonData.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('No cloud backup found'),
            backgroundColor: AppTheme.warningAmber,
          ));
        }
        return;
      }
      await _dbService.clearAllData(userId);
      await _dbService.importData(jsonData);
      await _loadProfile();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Data restored from cloud ✓'),
          backgroundColor: AppTheme.successGreen,
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Restore failed: ${ErrorHelper.friendly(e)}'),
          backgroundColor: AppTheme.accentCoral,
        ));
      }
    }
  }

  // ── Danger zone ───────────────────────────────────────────────────────────

  Future<void> _clearAllData() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear All Data'),
        content: const SizedBox(
          width: double.maxFinite,
          child: Text(
              'This will permanently delete all your local data. This cannot be undone.'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: TextButton.styleFrom(
                  foregroundColor: AppTheme.accentCoral),
              child: const Text('Delete All')),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await _dbService.clearAllData(_authService.currentUserId!);
      await _notificationService.cancelAllNotifications();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('All local data cleared'),
          backgroundColor: AppTheme.successGreen,
        ));
        Navigator.of(context).pop();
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

  Future<void> _signOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sign Out'),
        content: const SizedBox(
          width: double.maxFinite,
          child: Text('Are you sure you want to sign out?'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: TextButton.styleFrom(
                  foregroundColor: AppTheme.accentCoral),
              child: const Text('Sign Out')),
        ],
      ),
    );
    if (confirmed != true) return;

    // Scheduled reminders survive sign-out, so without this the previous
    // user's medication names would keep appearing on the next person's
    // lock screen. The home screen reschedules on the next sign-in.
    await _notificationService.cancelAllNotifications();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('reminders_owner');

    await _authService.signOut();
    // Rebuild the stack with a fresh AuthGate as root. Several flows
    // (profile setup, notification taps) replace the original root route,
    // so popping to root is not guaranteed to land on a live AuthGate.
    if (mounted) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const AuthGate()),
        (route) => false,
      );
    }
  }

  Future<void> _switchRole() async {
    final profile = _userProfile;
    if (profile == null) return;

    final toDoctor = profile.role == 'patient';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(toDoctor ? 'Switch to Doctor Mode?' : 'Switch to Patient Mode?'),
        content: SizedBox(
          width: double.maxFinite,
          child: Text(toDoctor
              ? 'You will see the doctor dashboard with your patients and alerts. '
                  'Your personal medication data is kept safe and will return when '
                  'you switch back.'
              : 'You will see the patient home screen with medications and reminders. '
                  'Your patient connections are kept safe and will return when you '
                  'switch back. While in patient mode, new patients cannot find you '
                  'in doctor search.'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Switch')),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      final updated = profile.copyWith(
        role: toDoctor ? 'doctor' : 'patient',
        updatedAt: DateTime.now(),
      );
      await _authService.updateUserProfile(updated);
      await _dbService.updateUserProfile(updated);
      if (mounted) {
        setState(() => _userProfile = updated);
        // Invalidate AuthGate's cached profile, then return to root so it
        // re-routes to the correct home for the new role.
        profileRefreshTick.value++;
        Navigator.of(context).popUntil((route) => route.isFirst);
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

  Future<void> _setThemeMode(ThemeMode mode) async {
    themeModeNotifier.value = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('theme_mode',
        mode == ThemeMode.dark ? 'dark' : mode == ThemeMode.light ? 'light' : 'system');
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16.0),
              children: [
                // ── Profile card
                Card(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                  child: Column(
                    children: [
                      Padding(
                        padding:
                            const EdgeInsets.fromLTRB(20, 20, 20, 12),
                        child: Row(
                          children: [
                            _buildAvatarWidget(),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                children: [
                                  Text(_userProfile?.name ?? 'No name',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium),
                                  const SizedBox(height: 2),
                                  Text(_userProfile?.email ?? '',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall),
                                  if (_userProfile?.username != null) ...[
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        Text('@${_userProfile!.username}',
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall
                                                ?.copyWith(
                                                    color:
                                                        AppTheme.primaryBlue,
                                                    fontWeight:
                                                        FontWeight.w600)),
                                        const SizedBox(width: 6),
                                        InkWell(
                                          onTap: () {
                                            Clipboard.setData(ClipboardData(
                                                text:
                                                    _userProfile!.username!));
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(const SnackBar(
                                              content: Text(
                                                  'Username copied. Share it '
                                                  'with your doctor.'),
                                              duration: Duration(seconds: 2),
                                            ));
                                          },
                                          child: const Icon(Icons.copy,
                                              size: 14,
                                              color: AppTheme.subtleGrey),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.edit_outlined),
                        title: const Text('Edit Profile'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _openEditProfileSheet,
                      ),
                      if (_userProfile != null) ...[
                        const Divider(height: 1),
                        ListTile(
                          leading: Icon(
                            _userProfile!.isDoctor
                                ? Icons.person_outline
                                : Icons.medical_services_outlined,
                            color: AppTheme.primaryBlue,
                          ),
                          title: Text(_userProfile!.isDoctor
                              ? 'Switch to Patient Mode'
                              : 'Switch to Doctor Mode'),
                          subtitle: Text(_userProfile!.isDoctor
                              ? 'Currently in doctor mode'
                              : 'Currently in patient mode'),
                          trailing: const Icon(Icons.swap_horiz),
                          onTap: _switchRole,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // ── Appearance
                Card(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding:
                              const EdgeInsets.only(left: 4, bottom: 12),
                          child: Text('Appearance',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(color: AppTheme.subtleGrey)),
                        ),
                        ValueListenableBuilder<ThemeMode>(
                          valueListenable: themeModeNotifier,
                          builder: (context, currentMode, _) {
                            return Row(
                              children: [
                                Expanded(
                                  child: _ThemeModeButton(
                                    icon: Icons.wb_sunny_outlined,
                                    label: 'Light',
                                    selected:
                                        currentMode == ThemeMode.light,
                                    onTap: () =>
                                        _setThemeMode(ThemeMode.light),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _ThemeModeButton(
                                    icon: Icons.brightness_3_outlined,
                                    label: 'Dark',
                                    selected:
                                        currentMode == ThemeMode.dark,
                                    onTap: () =>
                                        _setThemeMode(ThemeMode.dark),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _ThemeModeButton(
                                    icon: Icons.brightness_auto_outlined,
                                    label: 'Auto',
                                    selected:
                                        currentMode == ThemeMode.system,
                                    onTap: () =>
                                        _setThemeMode(ThemeMode.system),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // ── Reminder style
                Card(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(left: 4, bottom: 4),
                          child: Text('Reminder Style',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(color: AppTheme.subtleGrey)),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(left: 4, bottom: 12),
                          child: Text(
                            'Alarm wakes your screen; Notification appears silently in the tray.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: _ThemeModeButton(
                                icon: Icons.notifications_outlined,
                                label: 'Notification',
                                selected: _reminderStyle == ReminderStyle.notification,
                                onTap: () => _setReminderStyle(ReminderStyle.notification),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _ThemeModeButton(
                                icon: Icons.alarm,
                                label: 'Alarm',
                                selected: _reminderStyle == ReminderStyle.alarm,
                                onTap: () => _setReminderStyle(ReminderStyle.alarm),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // ── Patient alerts (doctors only)
                if (_userProfile?.isDoctor == true) ...[
                  Card(
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding:
                                const EdgeInsets.only(left: 4, bottom: 4),
                            child: Text('Patient Alerts',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleSmall
                                    ?.copyWith(color: AppTheme.subtleGrey)),
                          ),
                          Padding(
                            padding:
                                const EdgeInsets.only(left: 4, bottom: 8),
                            child: Text(
                              'Choose which alerts about your patients appear '
                              'on your dashboard.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Low medication stock'),
                            subtitle: const Text(
                                'When a patient has 7 or fewer pills left'),
                            value: _notifyLowStock,
                            activeThumbColor: AppTheme.primaryBlue,
                            onChanged: (v) {
                              setState(() => _notifyLowStock = v);
                              _setDoctorAlertPref('doc_notify_low_stock', v);
                            },
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Missed doses'),
                            subtitle: const Text(
                                'When a patient skips doses repeatedly'),
                            value: _notifyMissedDoses,
                            activeThumbColor: AppTheme.primaryBlue,
                            onChanged: (v) {
                              setState(() => _notifyMissedDoses = v);
                              _setDoctorAlertPref(
                                  'doc_notify_missed_doses', v);
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // ── Cloud backup
                Card(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.cloud_upload_outlined),
                        title: const Text('Backup to Cloud'),
                        subtitle:
                            const Text('Save your data to Supabase'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _backupToCloud,
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.cloud_download_outlined),
                        title: const Text('Restore from Cloud'),
                        subtitle: const Text(
                            'Overwrite local data from cloud backup'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _restoreFromCloud,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // ── Danger zone
                Card(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(
                            Icons.delete_forever_outlined,
                            color: AppTheme.accentCoral),
                        title: const Text('Clear All Data',
                            style:
                                TextStyle(color: AppTheme.accentCoral)),
                        subtitle: const Text(
                            'Permanently delete all local data'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _clearAllData,
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.logout_outlined,
                            color: AppTheme.accentCoral),
                        title: const Text('Sign Out',
                            style: TextStyle(color: AppTheme.accentCoral)),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _signOut,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),
                Text('PillPal v1.0.0',
                    style: Theme.of(context).textTheme.bodySmall,
                    textAlign: TextAlign.center),
                const SizedBox(height: 4),
                Text(
                  'Made with ❤️ by Aleem · LAUTECH',
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: AppTheme.primaryBlue),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
              ],
            ),
    );
  }

  Widget _buildAvatarWidget() {
    return GestureDetector(
      onTap: _isUploadingAvatar ? null : _pickAndUploadAvatar,
      child: Stack(
        children: [
          CircleAvatar(
            radius: 30,
            backgroundColor: AppTheme.primaryBlue.withValues(alpha: 0.15),
            backgroundImage: (_userProfile?.avatarUrl != null &&
                    _userProfile!.avatarUrl!.isNotEmpty)
                ? NetworkImage(_userProfile!.avatarUrl!)
                : null,
            child: (_userProfile?.avatarUrl == null ||
                    _userProfile!.avatarUrl!.isEmpty)
                ? Text(
                    (_userProfile?.name.isNotEmpty == true)
                        ? _userProfile!.name[0].toUpperCase()
                        : '?',
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primaryBlue,
                    ),
                  )
                : null,
          ),
          if (_isUploadingAvatar)
            Positioned.fill(
              child: CircleAvatar(
                radius: 30,
                backgroundColor: Colors.black38,
                child: const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor:
                          AlwaysStoppedAnimation<Color>(Colors.white)),
                ),
              ),
            ),
          Positioned(
            bottom: 0,
            right: 0,
            child: Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: AppTheme.primaryBlue,
                shape: BoxShape.circle,
                border: Border.all(
                    color: Theme.of(context).colorScheme.surface,
                    width: 1.5),
              ),
              child: const Icon(Icons.camera_alt,
                  size: 12, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}

/// Small segmented-style button for theme selection
class _ThemeModeButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ThemeModeButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: selected
              ? AppTheme.primaryBlue
              : AppTheme.primaryBlue.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            Icon(icon,
                size: 20,
                color: selected ? Colors.white : AppTheme.primaryBlue),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white : AppTheme.primaryBlue,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
